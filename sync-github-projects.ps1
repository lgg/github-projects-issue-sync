& {
    # GitHub Projects Issue Sync v1.0.0
    # Compatible with Windows PowerShell 5.1 and PowerShell 7.
    $ErrorActionPreference = 'Stop'
    $FieldName = 'RepoVisibility'
    $MaxRetries = 3
    $RetryDelay = 5
    $MutationDelay = 1

    if (!(Get-Command gh -CommandType Application -ErrorAction SilentlyContinue)) {
        throw 'Install GitHub CLI (https://cli.github.com/) first.'
    }

    function Invoke-Gh {
        param([string[]]$Arguments, [string]$Body)
        $HasBody = $PSBoundParameters.ContainsKey('Body')
        $ErrorFile = [IO.Path]::GetTempFileName()
        try {
            for ($Attempt = 0; $Attempt -le $MaxRetries; $Attempt++) {
                Clear-Content -LiteralPath $ErrorFile
                $OldPreference = $ErrorActionPreference
                # Prevent native stderr/nonzero exit from bypassing retry handling.
                $ErrorActionPreference = 'Continue'
                $PSNativeCommandUseErrorActionPreference = $false
                try {
                    if ($HasBody) {
                        $Raw = $Body | & gh @Arguments 2> $ErrorFile
                    } else {
                        $Raw = & gh @Arguments 2> $ErrorFile
                    }
                    $Code = $LASTEXITCODE
                } finally {
                    $ErrorActionPreference = $OldPreference
                }
                $ErrorText = [string](Get-Content -LiteralPath $ErrorFile -Raw)
                if ($Code -eq 0) { return $Raw }
                if ($ErrorText -notmatch '(?i)\bTLS\b') {
                    throw "GitHub CLI failed (exit $Code): $ErrorText"
                }
                if ($Attempt -eq $MaxRetries) {
                    throw "TLS error after $MaxRetries retries. $ErrorText"
                }
                Write-Host "[TLS] Retry $($Attempt + 1)/$MaxRetries in $RetryDelay seconds..." -ForegroundColor Yellow
                Start-Sleep -Seconds $RetryDelay
            }
        } finally {
            Remove-Item -LiteralPath $ErrorFile -Force -ErrorAction SilentlyContinue
        }
    }

    function Invoke-GraphQL {
        param([string]$Query, [hashtable]$Variables = @{})
        $Body = @{ query = $Query; variables = $Variables } |
            ConvertTo-Json -Depth 20 -Compress
        $Raw = Invoke-Gh -Arguments @('api','graphql','--hostname','github.com','--input','-') -Body $Body
        $Response = ConvertFrom-Json -InputObject ($Raw -join [Environment]::NewLine)
        if ($Response.errors) {
            throw ($Response.errors | ConvertTo-Json -Depth 10)
        }
        if ($null -eq $Response.data) { throw 'Empty GraphQL response.' }
        $Response.data
    }

    function Get-Rows {
        param([string]$Endpoint, [string]$Jq)
        Invoke-Gh -Arguments @('api',$Endpoint,'--hostname','github.com','--paginate','--jq',$Jq)
    }

    function Select-Number {
        param([object[]]$Choices, [string]$Prompt)
        foreach ($Choice in $Choices) {
            Write-Host "  $($Choice.number): $($Choice.name)"
        }
        $Number = 0
        $InputText = Read-Host $Prompt
        if (![int]::TryParse($InputText, [ref]$Number)) {
            throw 'Enter a number from the list.'
        }
        $Match = @($Choices | Where-Object { $_.number -eq $Number })
        if ($Match.Count -ne 1) { throw 'Invalid selection.' }
        $Match[0]
    }

    function Get-ProjectConnection {
        param([string]$ProjectId, [ValidateSet('views','fields','items')][string]$Connection)
        # Only constant, allowlisted GraphQL fragments are interpolated.
        $Selection = switch ($Connection) {
            'views'  { 'id number name filter layout' }
            'fields' { '... on ProjectV2FieldCommon { id name } ... on ProjectV2SingleSelectField { options { id name } }' }
            'items'  { 'id isArchived content { ... on Issue { id url repository { nameWithOwner } } ... on PullRequest { id url repository { nameWithOwner } } } fieldValueByName(name: "RepoVisibility") { ... on ProjectV2ItemFieldSingleSelectValue { name } }' }
        }
        $Query = 'query($id: ID!, $cursor: String) { node(id: $id) { ... on ProjectV2 { ' +
            $Connection + '(first: 100, after: $cursor) { nodes { ' +
            $Selection + ' } pageInfo { hasNextPage endCursor } } } } }'
        $Cursor = $null
        do {
            $Data = Invoke-GraphQL -Query $Query -Variables @{ id = $ProjectId; cursor = $Cursor }
            $Page = $Data.node.$Connection
            if ($null -eq $Page -or $null -eq $Page.pageInfo) { throw "Cannot read project $Connection." }
            foreach ($Node in $Page.nodes) { if ($null -ne $Node) { $Node } }
            $Next = $Page.pageInfo.endCursor
            if ($Page.pageInfo.hasNextPage -and (!$Next -or $Next -eq $Cursor)) { throw 'Invalid pagination cursor.' }
            $Cursor = $Next
        } while ($Page.pageInfo.hasNextPage)
    }

    # Discover the active account and all its personal Projects v2.
    $Owner = Invoke-Gh -Arguments @('api','user','--hostname','github.com','--jq','.login')
    if (!$Owner) { throw 'No authenticated account. Run gh auth login first.' }
    Write-Host "Authenticated as $Owner" -ForegroundColor Green

    $Projects = @(
        $Cursor = $null
        do {
            $Data = Invoke-GraphQL -Query '
                query($cursor: String) {
                    viewer {
                        login
                        projectsV2(first: 100, after: $cursor) {
                            nodes { id number title public closed viewerCanUpdate url }
                            pageInfo { hasNextPage endCursor }
                        }
                    }
                }' -Variables @{ cursor = $Cursor }
            if ($Data.viewer.login -ne $Owner) { throw 'Authenticated account changed.' }
            $Page = $Data.viewer.projectsV2
            if ($null -eq $Page -or $null -eq $Page.pageInfo) { throw 'Cannot list personal projects. Check project permissions.' }
            foreach ($Node in $Page.nodes) {
                if ($null -ne $Node -and !$Node.public -and !$Node.closed -and $Node.viewerCanUpdate) {
                    [PSCustomObject]@{ number = $Node.number; name = $Node.title; id = $Node.id; url = $Node.url }
                }
            }
            $Next = $Page.pageInfo.endCursor
            if ($Page.pageInfo.hasNextPage -and (!$Next -or $Next -eq $Cursor)) { throw 'Invalid project cursor.' }
            $Cursor = $Next
        } while ($Page.pageInfo.hasNextPage)
    )
    if (!$Projects.Count) { throw 'Create an open, private personal GitHub Project with two views first.' }
    Write-Host 'Available private projects:' -ForegroundColor Cyan
    $Project = Select-Number -Choices $Projects -Prompt 'Project number'

    $Views = @(Get-ProjectConnection -ProjectId $Project.id -Connection views)
    if ($Views.Count -lt 2) { throw 'Create two views in the selected project first.' }
    Write-Host 'Select the view for public repositories:' -ForegroundColor Cyan
    $PublicView = Select-Number -Choices $Views -Prompt 'Public view number'
    Write-Host 'Select the view for private repositories:' -ForegroundColor Cyan
    $PrivateView = Select-Number -Choices $Views -Prompt 'Private view number'
    if ($PublicView.id -eq $PrivateView.id) { throw 'Choose two different views.' }

    # Get every owned repository, including forks; no search-result cap.
    $Repos = @(
        Get-Rows -Endpoint 'user/repos?affiliation=owner&visibility=all&per_page=100' -Jq '.[] | [.full_name,.visibility,.has_issues] | @tsv' |
            ForEach-Object {
                $Name, $Visibility, $HasIssues = $_ -split [char]9
                if ($Name -like "$Owner/*") {
                    if ($Visibility -notin @('public','private')) { throw "Unsupported repository visibility: $Visibility" }
                    [PSCustomObject]@{ Name = $Name; Visibility = $Visibility; HasIssues = ($HasIssues -eq 'true') }
                }
            }
    )
    $RepoMap = @{}
    foreach ($Repo in $Repos) { $RepoMap[$Repo.Name] = $Repo.Visibility }
    Write-Host "Repositories: $($Repos.Count)"
    Write-Host "Public: $(@($Repos | Where-Object Visibility -eq 'public').Count)"
    Write-Host "Private: $(@($Repos | Where-Object Visibility -eq 'private').Count)"
    if (!$Repos.Count) { throw 'No owned repositories returned. Check account and repo permissions.' }

    # Validate the field and list all existing items before writing anything.
    $Fields = @(Get-ProjectConnection -ProjectId $Project.id -Connection fields)
    $MatchesByName = @($Fields | Where-Object name -eq $FieldName)
    if ($MatchesByName.Count -gt 1) { throw 'Multiple RepoVisibility fields exist.' }
    $Field = $null
    if ($MatchesByName.Count -eq 1) {
        $Field = $MatchesByName[0]
        if (@($Field.options | Where-Object name -eq 'Public').Count -ne 1 -or
            @($Field.options | Where-Object name -eq 'Private').Count -ne 1) {
            throw 'Existing RepoVisibility field must be a single-select with Public and Private options.'
        }
    }
    # Reading fieldValueByName is only needed after the field exists.
    $Existing = @{}
    $ExistingByUrl = @{}
    $Items = @()
    if ($Field) {
        $Items = @(Get-ProjectConnection -ProjectId $Project.id -Connection items)
    }

    $PublicFilter = 'RepoVisibility:Public'
    $PrivateFilter = 'RepoVisibility:Private'
    Write-Host "Project: $($Project.name)"
    Write-Host "Public view: $($PublicView.name) -> $PublicFilter"
    Write-Host "Private view: $($PrivateView.name) -> $PrivateFilter"
    if ($PublicView.filter -ne $PublicFilter -or $PrivateView.filter -ne $PrivateFilter) {
        Write-Host 'The selected view filters will be replaced; other views and layout settings are untouched.' -ForegroundColor Yellow
        if ((Read-Host 'Apply these filters and sync? [y/N]') -ne 'y') { Write-Host 'Cancelled.'; return }
    }

    # Create the field once. Reuse it on subsequent runs.
    if (!$Field) {
        $Created = Invoke-GraphQL -Query '
            mutation($project: ID!, $name: String!) {
                createProjectV2Field(input: {
                    projectId: $project, name: $name, dataType: SINGLE_SELECT,
                    singleSelectOptions: [
                        { name: "Public", color: GREEN, description: "Public repositories" },
                        { name: "Private", color: BLUE, description: "Private repositories" }
                    ]
                }) {
                    projectV2Field { ... on ProjectV2SingleSelectField { id name options { id name } } }
                }
            }' -Variables @{ project = $Project.id; name = $FieldName }
        $Field = $Created.createProjectV2Field.projectV2Field
        if (!$Field.id) { throw 'Could not create RepoVisibility.' }
        Start-Sleep -Seconds $MutationDelay
        $Items = @(Get-ProjectConnection -ProjectId $Project.id -Connection items)
    }

    $Options = @{}
    foreach ($Option in $Field.options) { $Options[$Option.name] = $Option.id }
    if (!$Options['Public'] -or !$Options['Private']) { throw 'Missing RepoVisibility options.' }
    foreach ($Item in $Items) {
        if ($Item.content.id) { $Existing[$Item.content.id] = $Item }
        if ($Item.content.url) { $ExistingByUrl[$Item.content.url] = $Item }
    }
    Write-Host "Existing project cards: $($ExistingByUrl.Count)" -ForegroundColor Green

    $UpdateView = '
        mutation($id: ID!, $filter: String!) {
            updateProjectV2View(input: { viewId: $id, filter: $filter }) {
                projectV2View { id filter }
            }
        }'
    $ViewUpdates = @(
        @{ View = $PublicView; Filter = $PublicFilter },
        @{ View = $PrivateView; Filter = $PrivateFilter }
    )
    foreach ($Entry in $ViewUpdates) {
        if ($Entry.View.filter -ne $Entry.Filter) {
            $Result = Invoke-GraphQL -Query $UpdateView -Variables @{ id = $Entry.View.id; filter = $Entry.Filter }
            if ($Result.updateProjectV2View.projectV2View.id -ne $Entry.View.id) { throw 'View update failed.' }
            Start-Sleep -Seconds $MutationDelay
        }
    }

    $AddQuery = '
        mutation($project: ID!, $issue: ID!) {
            addProjectV2ItemById(input: { projectId: $project, contentId: $issue }) { item { id } }
        }'
    $SetFieldQuery = '
        mutation($project: ID!, $item: ID!, $field: ID!, $option: String!) {
            updateProjectV2ItemFieldValue(input: {
                projectId: $project, itemId: $item, fieldId: $field,
                value: { singleSelectOptionId: $option }
            }) { projectV2Item { id } }
        }'

    function Set-Visibility {
        param([string]$ItemId, [string]$Visibility)
        $OptionId = $Options[$Visibility]
        if (!$OptionId) { throw "Unsupported visibility: $Visibility" }
        $Result = Invoke-GraphQL -Query $SetFieldQuery -Variables @{
            project = $Project.id; item = $ItemId; field = $Field.id; option = $OptionId
        }
        if ($Result.updateProjectV2ItemFieldValue.projectV2Item.id -ne $ItemId) { throw 'Classification failed.' }
        Start-Sleep -Seconds $MutationDelay
    }

    $Added = 0
    $PublicAdded = 0
    $PrivateAdded = 0
    $Repaired = 0
    $Skipped = 0
    $ArchivedSkipped = 0
    $Scanned = 0
    try {
        # Repair partial imports and handle repository visibility changes.
        foreach ($Item in $Existing.Values) {
            if ($Item.isArchived) { continue }
            $Name = $Item.content.repository.nameWithOwner
            if (!$Name -or !$RepoMap.ContainsKey($Name)) { continue }
            $Visibility = $RepoMap[$Name]
            if ($Item.fieldValueByName.name -ne $Visibility) {
                Set-Visibility -ItemId $Item.id -Visibility $Visibility
                $Repaired++
                Write-Host "[UPDATED] $($Item.content.url)" -ForegroundColor Yellow
            }
        }

        foreach ($Repo in $Repos) {
            $Scanned++
            if (!$Repo.HasIssues) { continue }
            Write-Host "[$Scanned/$($Repos.Count)] $($Repo.Name)" -ForegroundColor Cyan
            $Issues = @(Get-Rows -Endpoint "repos/$($Repo.Name)/issues?state=open&per_page=100" -Jq '.[] | select(.pull_request == null) | [.node_id,.html_url] | @tsv')
            foreach ($Issue in $Issues) {
                $NodeId, $Url = $Issue -split [char]9
                if (!$NodeId -or !$Url) { throw 'Invalid issue data.' }
                $Known = $null
                if ($Existing.ContainsKey($NodeId)) { $Known = $Existing[$NodeId] }
                elseif ($ExistingByUrl.ContainsKey($Url)) { $Known = $ExistingByUrl[$Url] }
                if ($Known) {
                    $Skipped++
                    if ($Known.isArchived) { $ArchivedSkipped++ }
                    Write-Host "[SKIP] $Url" -ForegroundColor DarkGray
                    continue
                }

                # GitHub's add mutation returns the existing item ID if already added.
                $Result = Invoke-GraphQL -Query $AddQuery -Variables @{ project = $Project.id; issue = $NodeId }
                $ItemId = $Result.addProjectV2ItemById.item.id
                if (!$ItemId) { throw "Cannot add issue: $Url" }
                Start-Sleep -Seconds $MutationDelay
                Set-Visibility -ItemId $ItemId -Visibility $Repo.Visibility
                $Known = [PSCustomObject]@{ id = $ItemId; isArchived = $false }
                $Existing[$NodeId] = $Known
                $ExistingByUrl[$Url] = $Known
                $Added++
                if ($Repo.Visibility -eq 'public') { $PublicAdded++ } else { $PrivateAdded++ }
                Write-Host "[+$Added] [$($Repo.Visibility)] $Url" -ForegroundColor Green
            }
        }
        Write-Host 'Sync completed.' -ForegroundColor Green
    } catch {
        Write-Host 'Sync stopped. Completed changes remain; rerun to resume.' -ForegroundColor Red
        throw
    } finally {
        Write-Host '========== RESULTS ==========' -ForegroundColor Cyan
        Write-Host "Repositories visited: $Scanned/$($Repos.Count)"
        Write-Host "Public issues added:  $PublicAdded"
        Write-Host "Private issues added: $PrivateAdded"
        Write-Host "Existing updated:     $Repaired"
        Write-Host "Already imported:     $Skipped (archived: $ArchivedSkipped)"
        Write-Host "Project: $($Project.url)"
        Write-Host "Public:  $($Project.url)/views/$($PublicView.number)"
        Write-Host "Private: $($Project.url)/views/$($PrivateView.number)"
    }
}
