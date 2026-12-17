<#
.SYNOPSIS
Installs the backend and frontend agent definitions for supported AI tools.

.DESCRIPTION
Reads the canonical Markdown files in agents\ and writes tool-specific copies
for Copilot, Claude Code, and Codex. Codex requires TOML, so its generated file
embeds the Markdown instructions in developer_instructions. Generated files
are snapshots, not live links; rerun this script after editing a canonical file.

.PARAMETER Scope
Selects which copies to update: User installs to the current user profile,
Workspace installs to this repository, and All updates both locations.

.PARAMETER UserProfileRoot
Overrides the current user's profile root for User or All scope. This is useful
for testing or installing for a different profile.

.EXAMPLE
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\path\to\ai-agents\scripts\install-agents.ps1"

.EXAMPLE
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\path\to\ai-agents\scripts\install-agents.ps1" -Scope All -WhatIf

.NOTES
Edit only agents\backend.md and agents\frontend.md, then rerun this script to
regenerate the vendor-specific files. Supports -WhatIf and -Confirm.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateSet('User', 'Workspace', 'All')]
    [string]$Scope = 'User',
    [string]$UserProfileRoot = $HOME
)

$ErrorActionPreference = 'Stop'

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$sourceDirectory = Join-Path $repositoryRoot 'agents'
$UserProfileRoot = [System.IO.Path]::GetFullPath($UserProfileRoot)
$agentNames = @('backend', 'frontend')
$utf8WithoutBom = New-Object System.Text.UTF8Encoding($false)

# Loads one canonical Markdown definition and validates the metadata needed to
# generate vendor formats. Throws when the file or required front matter is invalid.
function Get-AgentSource {
    param([Parameter(Mandatory = $true)][string]$Name)

    $path = Join-Path $sourceDirectory "$Name.md"
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Canonical agent definition not found: $path"
    }

    $content = [System.IO.File]::ReadAllText($path)
    $frontmatterMatch = [regex]::Match(
        $content,
        '(?s)\A---\r?\n(?<header>.*?)\r?\n---\r?\n(?<body>.*)\z'
    )
    if (-not $frontmatterMatch.Success) {
        throw "Agent definition must have valid name and quoted description front matter: $path"
    }

    $header = $frontmatterMatch.Groups['header'].Value
    $nameMatch = [regex]::Match($header, '(?m)^name:\s*(?<value>[a-zA-Z0-9_-]+)\s*$')
    $descriptionMatch = [regex]::Match($header, '(?m)^description:\s*"(?<value>[^"]+)"\s*$')
    if (-not $nameMatch.Success -or $nameMatch.Groups['value'].Value -ne $Name) {
        throw "Agent front matter must declare name '$Name': $path"
    }
    if (-not $descriptionMatch.Success) {
        throw "Agent front matter must declare a double-quoted description: $path"
    }

    return [pscustomobject]@{
        Name = $Name
        Description = $descriptionMatch.Groups['value'].Value
        Markdown = $content
        Instructions = $frontmatterMatch.Groups['body'].Value.Trim()
    }
}

# TOML basic strings support the JSON escaping emitted here, keeping embedded
# multiline instructions valid without hand-written escape handling.
function ConvertTo-TomlString {
    param([Parameter(Mandatory = $true)][string]$Value)

    # JSON basic strings use compatible escaping for the TOML strings here.
    return ConvertTo-Json -InputObject $Value -Compress
}

# Builds a Codex agent file with the full canonical instruction body. Codex
# cannot follow relative Markdown references from its role configuration.
function New-CodexAgentToml {
    param([Parameter(Mandatory = $true)]$Agent)

    $instructions = ConvertTo-TomlString -Value $Agent.Instructions
    return @(
        "name = $(ConvertTo-TomlString -Value $Agent.Name)"
        "description = $(ConvertTo-TomlString -Value $Agent.Description)"
        "developer_instructions = $instructions"
        ''
    ) -join "`n"
}

# Creates a target directory when needed and writes the generated definition.
# ShouldProcess keeps both directory creation and file replacement compatible
# with -WhatIf and -Confirm.
function Write-AgentFile {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )

    $directory = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
        if ($PSCmdlet.ShouldProcess($directory, 'Create agent directory')) {
            New-Item -ItemType Directory -Path $directory -Force | Out-Null
        }
    }

    if ($PSCmdlet.ShouldProcess($Path, 'Install generated agent definition')) {
        [System.IO.File]::WriteAllText($Path, $Content, $utf8WithoutBom)
        Write-Output "Installed $Path"
    }
}

# Generate each tool-specific format from the same canonical source, so no
# vendor copy needs to be edited independently.
foreach ($agentName in $agentNames) {
    $agent = Get-AgentSource -Name $agentName

    if ($Scope -in @('User', 'All')) {
        $userTargets = @(
            @{
                Path = Join-Path $UserProfileRoot ".copilot\agents\$agentName.agent.md"
                Content = $agent.Markdown
            },
            @{
                Path = Join-Path $UserProfileRoot ".claude\agents\$agentName.md"
                Content = $agent.Markdown
            },
            @{
                Path = Join-Path $UserProfileRoot ".codex\agents\$agentName.toml"
                Content = New-CodexAgentToml -Agent $agent
            }
        )

        foreach ($target in $userTargets) {
            Write-AgentFile -Path $target.Path -Content $target.Content
        }
    }

    if ($Scope -in @('Workspace', 'All')) {
        $workspaceTargets = @(
            @{
                Path = Join-Path $repositoryRoot ".github\agents\$agentName.agent.md"
                Content = $agent.Markdown
            },
            @{
                Path = Join-Path $repositoryRoot ".claude\agents\$agentName.md"
                Content = $agent.Markdown
            },
            @{
                Path = Join-Path $repositoryRoot ".codex\agents\$agentName.toml"
                Content = New-CodexAgentToml -Agent $agent
            }
        )

        foreach ($target in $workspaceTargets) {
            Write-AgentFile -Path $target.Path -Content $target.Content
        }
    }

}

Write-Output 'Source of truth: agents\backend.md and agents\frontend.md.'
Write-Output 'Generated files do not update automatically. Rerun this script after editing a canonical file.'
if ($Scope -eq 'User') {
    Write-Output 'Only user-level files were synchronized. Use -Scope All to also regenerate workspace files.'
}
