<p align="center">
  <img src="docs/assets/logo.svg" alt="GitHub Projects Issue Sync logo" width="200"/>
</p>

<h1 align="center">GitHub Projects Issue Sync</h1>

<p align="center">
  <strong>All your GitHub issues. One project. Two organized views.</strong>
</p>

<p align="center">
  <a href="https://learn.microsoft.com/powershell/">
    <img src="https://img.shields.io/badge/PowerShell-5.1%20%7C%207-5391FE?logo=powershell&amp;logoColor=white" alt="PowerShell 5.1 and 7"/>
  </a>
  <a href="https://cli.github.com/">
    <img src="https://img.shields.io/badge/GitHub%20CLI-required-24292f?logo=github&amp;logoColor=white" alt="GitHub CLI required"/>
  </a>
  <a href="./sync-github-projects.ps1">
    <img src="https://img.shields.io/badge/version-1.0.0-blue" alt="Script version 1.0.0"/>
  </a>
  <a href="https://github.com/lgg/github-projects-issue-sync/commits/master">
    <img src="https://img.shields.io/github/last-commit/lgg/github-projects-issue-sync" alt="Last commit"/>
  </a>
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#full-copy-and-paste-script">Copy script</a> ·
  <a href="./sync-github-projects.ps1">Download script</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#troubleshooting">Troubleshooting</a>
</p>

> Import open issues from all your personal public and private GitHub repositories into a single GitHub Project, with separate views for each repository visibility.

No hardcoded account names, project IDs or repository lists. Run the same script whenever you want to refresh your project.

## Features

- Detect the active GitHub CLI account automatically.
- Select an existing private personal GitHub Project and two of its views interactively.
- Scan all owned repositories, including forks with Issues enabled, using API pagination.
- Add existing open issues as linked project cards, without copying issues or creating duplicates.
- Create or reuse a single-select field named `RepoVisibility` with `Public` and `Private` options.
- Configure the selected views using short filters instead of a potentially oversized list of repository names.
- Preserve existing card statuses, priorities, and other custom fields; repair missing or outdated visibility values.
- Retry TLS failures up to three times after the first attempt, waiting five seconds before each retry. Stop on persistent failures or other errors.
- Resume safely by rerunning the script. No local state or configuration file is required.
- Compatible by design with Windows PowerShell 5.1 and PowerShell 7.

## How it works

```mermaid
flowchart TD
    A[Owned repositories] --> B[Open issues]
    B --> C[One private GitHub Project]
    C --> D["RepoVisibility: Public"]
    C --> E["RepoVisibility: Private"]
    D --> F[Public view]
    E --> G[Private view]
```

The two views are not separate projects. They display different cards from a shared project using the `RepoVisibility` field. The script updates only the visibility field and the selected view filters; your board layout, columns and other view settings remain intact.

## Quick start

### 1. Prerequisites

- Windows PowerShell 5.1 or PowerShell 7.
- [GitHub CLI](https://cli.github.com/) installed and accessible as `gh`.
- A GitHub.com account with access to its repositories and permission to edit its personal Projects.
- One **private** GitHub Project with two existing views (Board is recommended, but other layouts are also supported).

Open your personal Projects page via your GitHub profile and create a private project if needed. Create two views, for example **Public Repos** and **Private Repos**. The names are arbitrary.

### 2. Authenticate once

Check your current account and authentication:

```powershell
gh auth status
```

If you are not signed in, run:

```powershell
gh auth login --hostname github.com
```

For standard GitHub CLI OAuth authentication, grant the repository and project scopes if they are missing:

```powershell
gh auth refresh --hostname github.com --scopes repo,project
```

Do not run the refresh command every time. The sync script does not log in, refresh credentials, print tokens or request credentials itself. If you use an externally supplied token, configure its repository access and project write permissions separately.

### 3. Run the script

**Option A — copy and paste:** copy the entire [script below](#full-copy-and-paste-script) into your PowerShell console.

**Option B — run the downloaded file:** download [sync-github-projects.ps1](./sync-github-projects.ps1), open PowerShell in its directory, and run:

```powershell
.\sync-github-projects.ps1
```

If your execution policy blocks downloaded scripts, review the file and use the copy-and-paste option instead. No permanent execution-policy changes are necessary.

### 4. Select your project and views

The script lists open, writable private personal Projects for the authenticated account. Enter the project number, then the numbers of the views that should show public and private repository issues.

On the first run, confirm replacement of the selected view filters with `y`. This intentionally replaces existing filters in those two views; unrelated views remain unchanged. On future runs using the same views, no filter confirmation is required if the filters are unchanged.

### 5. Refresh later

Rerun the same script and select the same project and views. Already imported issues are skipped. Unclassified or incorrectly classified existing cards are repaired, and new open issues are added.

## What changes (and what does not)

| Item | Behavior |
| --- | --- |
| Public and private owned repositories | Scanned, including forks with Issues enabled |
| Open issues | Added as linked project items |
| Closed issues | Not newly imported |
| Pull requests | Not newly imported; existing PR cards can be classified |
| Existing cards | Deduplicated by issue node ID and URL |
| Archived cards | Preserved; not restored or reclassified |
| Existing status and priority | Preserved; the project's own workflows may react to new items |
| Repository visibility changes | Existing non-archived cards are reclassified on the next run |
| Draft cards and cards from other owners | Not classified; may be hidden by the view filters |
| Repository code, labels and issue content | Not edited |
| Project visibility | Never changed; public projects are excluded for privacy |
| CI / GitHub Actions | Not directly triggered by the script |

This is an additive sync, not a destructive mirror. It never removes cards, closes issues, deletes repositories or resets statuses. Use GitHub Projects' built-in workflows to manage statuses on issue closure and reopening. The script does not configure those workflows.

## Troubleshooting

| Problem | Solution |
| --- | --- |
| `gh` not found | Install GitHub CLI and reopen the terminal. |
| No private projects listed | Create or reopen a private personal project and grant project permissions. |
| Authorization / insufficient scope | Check `gh auth status`; grant missing scopes once. |
| Fewer than two views | Create two views in the selected project. |
| Incompatible `RepoVisibility` field | Use a single-select field with both `Public` and `Private` options. |
| TLS handshake timeout | The script waits 5 seconds and retries, up to 3 times. |
| Rate limit or other API error | The script stops. Resolve the cause and rerun. |
| Import interrupted | Rerun and select the same project and views; completed changes remain. |
| Cards not visible | Check the selected view filters, archive state and card visibility classification. |

**Scope and limits:** This tool targets personal GitHub.com accounts, not organization-owned projects or GitHub Enterprise Server. GitHub API and Projects capacity limits still apply. It scans only repositories the active credentials can access. Use one sync process at a time. Console output contains your repository names and issue URLs, including private ones; do not share logs publicly.

## Full copy-and-paste script

This is the same code as [sync-github-projects.ps1](./sync-github-projects.ps1). Copy the complete block including the outer braces.

```powershell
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
```

## API references

- [GitHub CLI: gh api](https://cli.github.com/manual/gh_api)
- [GitHub CLI: authentication refresh](https://cli.github.com/manual/gh_auth_refresh)
- [GitHub Projects API guide](https://docs.github.com/en/issues/planning-and-tracking-with-projects/automating-your-project/using-the-api-to-manage-projects)
- [GitHub GraphQL Projects reference](https://docs.github.com/en/graphql/reference/projects)
