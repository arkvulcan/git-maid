#!/usr/bin/env pwsh
<#
  洄汐 · Git 上传女仆 —— 给 DeepSeek Harness（DSH）用的项目收纳模式
  -----------------------------------------
  wake     醒来：自检 git / 仓库 / 钥匙 / 远端
  scan     只看一眼：会收什么、略过什么、拦下什么（不落盘）
  upload   收进 / 续收一个项目：清点 → 复制 → 记指纹 → 提交 → 打 tag → 推送 → Release → 回执
  push     单独重试推送
  release  单独补发最新版的 Release（可重复执行）
  check    核对收纳间里每一件东西是否还和指纹对得上（CI 也跑这条）
  list     列出已收进来的项目
  connect  第一次接上 GitHub：开张 → 建库（或复用）→ 配 remote / 署名 → 提交 → 推送
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('wake', 'scan', 'upload', 'push', 'release', 'check', 'list', 'connect')]
    [string]$Command = 'wake',

    [Parameter(Position = 1)]
    [string]$Path = '',

    [string]$Slug = '',
    [string]$Title = '',
    [string]$Notes = '',
    [string]$Sign = '洄汐',
    [string[]]$Exclude = @(),
    [switch]$WithMedia,
    [switch]$NoPush,
    [switch]$SkipRelease,
    [string]$RepoName = 'git-maid',
    [switch]$Public
)

# 记下 Title / Notes 是不是主人这次明确给的：续收时没给就沿用上一版。
$script:TitleGiven = $PSBoundParameters.ContainsKey('Title')
$script:NotesGiven = $PSBoundParameters.ContainsKey('Notes')

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop } catch { }

$script:RepoRoot = Split-Path -Parent $PSScriptRoot
$script:Policy = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'policy.json') -Encoding utf8 | ConvertFrom-Json
$script:Utf8 = [System.Text.UTF8Encoding]::new($false)
$script:Inv = [System.Globalization.CultureInfo]::InvariantCulture
$script:SecretRegexes = @(
    foreach ($p in $script:Policy.secretPatterns) {
        [pscustomobject]@{ name = [string]$p.name; regex = [regex]::new([string]$p.regex) }
    }
)
$script:ForbiddenSources = @()
# 用户主目录永远不该被整间收走。路径只从当前环境读，不写死任何人的目录。
$homeDir = [Environment]::GetFolderPath('UserProfile')
if ([string]::IsNullOrWhiteSpace($homeDir)) { $homeDir = if ($env:USERPROFILE) { $env:USERPROFILE } else { $env:HOME } }
if (-not [string]::IsNullOrWhiteSpace($homeDir)) { $script:ForbiddenSources += $homeDir.TrimEnd('\', '/') }

# ───────────────────────── 小工具 ─────────────────────────

function Write-Ok([string]$Msg) { Write-Host "  ✓ $Msg" -ForegroundColor Green }

function Fail([string]$Message) {
    Write-Host ""
    Write-Host "  ✗ $Message" -ForegroundColor Red
    exit 1
}

function Format-Size([long]$Bytes) {
    if ($Bytes -lt 1024) { return "$Bytes B" }
    if ($Bytes -lt 1048576) { return ([double]$Bytes / 1024).ToString('0.0', $script:Inv) + ' KiB' }
    if ($Bytes -lt 1073741824) { return ([double]$Bytes / 1048576).ToString('0.0', $script:Inv) + ' MiB' }
    return ([double]$Bytes / 1073741824).ToString('0.00', $script:Inv) + ' GiB'
}

# PowerShell 7.6 的 ConvertFrom-Json 会把 ISO 时间读成 DateTime；统一还原成 UTC 时间再格式化。
function Get-ManifestDate($Manifest) {
    $v = $Manifest.packedAt
    if ($v -is [DateTime]) { return $v.ToUniversalTime() }
    try { return [DateTime]::Parse([string]$v, $script:Inv, [System.Globalization.DateTimeStyles]::RoundtripKind).ToUniversalTime() }
    catch { return [DateTime]::MinValue }
}

function Get-RelPath([string]$Root, [string]$Full) {
    return ([System.IO.Path]::GetRelativePath($Root, $Full) -replace '\\', '/')
}

function Get-Git {
    param([string[]]$GitArgs)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & git -C $script:RepoRoot @GitArgs 2>&1
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $old
    }
    return [pscustomobject]@{ Code = [int]$code; Output = @($out | ForEach-Object { [string]$_ }) }
}

function Invoke-Git {
    param([string[]]$GitArgs, [switch]$Quiet)
    $r = Get-Git -GitArgs $GitArgs
    if (-not $Quiet) { foreach ($line in $r.Output) { if ($line) { Write-Host "    $line" } } }
    if ($r.Code -ne 0) { throw "git $($GitArgs[0]) 失败（exit $($r.Code)）：$($r.Output -join ' ')" }
}

# ───────────────────────── 清点与规矩 ─────────────────────────

function Test-PatternMatch([string]$RelPath, [string[]]$Patterns) {
    $norm = $RelPath.TrimEnd('/')
    if (-not $Patterns -or $Patterns.Count -eq 0) { return $false }
    $segs = $norm.Split('/')
    foreach ($raw in $Patterns) {
        if ([string]::IsNullOrWhiteSpace($raw)) { continue }
        $pat = ($raw -replace '\\', '/').Trim().Trim('/')
        if (-not $pat) { continue }
        if ($pat -notmatch '/') {
            foreach ($s in $segs) { if ($s -like $pat) { return $true } }
        } else {
            $rx = '^' + [regex]::Escape($pat).Replace('\*\*', '.*').Replace('\*', '[^/]*').Replace('\?', '[^/]') + '$'
            if ($norm -match $rx) { return $true }
        }
    }
    return $false
}

function Get-ExcludeReason {
    param([string]$RelPath, [string]$Name, [bool]$IsDir, [string[]]$ExtraPatterns, [bool]$IncludeMedia)
    $pol = $script:Policy
    if ($IsDir) {
        if ($pol.denyDirNames -contains $Name) { return '缓存/依赖/不该带走的目录' }
        if (Test-PatternMatch -RelPath $RelPath -Patterns $ExtraPatterns) { return '点名排除' }
        return $null
    }
    $ext = [System.IO.Path]::GetExtension($Name).ToLowerInvariant()
    if (-not $IncludeMedia -and ($pol.mediaExtensions -contains $ext)) { return '原片/音频（默认不带）' }
    foreach ($pat in $pol.denyFileNames) { if ($Name -like $pat) { return '名字像凭据/隐私文件' } }
    if ($pol.denyExtensions -contains $ext) { return '这类文件默认不收（凭据/日志/数据库…）' }
    if (Test-PatternMatch -RelPath $RelPath -Patterns $ExtraPatterns) { return '点名排除' }
    return $null
}

function Test-IsTextFile([string]$FullPath) {
    $fs = [System.IO.File]::OpenRead($FullPath)
    try {
        $buf = New-Object byte[] 8192
        $n = $fs.Read($buf, 0, $buf.Length)
        for ($i = 0; $i -lt $n; $i++) { if ($buf[$i] -eq 0) { return $false } }
        return $true
    } finally {
        $fs.Dispose()
    }
}

function Find-Secrets([string]$FullPath) {
    $hits = [System.Collections.Generic.List[object]]::new()
    if (-not (Test-IsTextFile -FullPath $FullPath)) { return @() }
    $reader = [System.IO.StreamReader]::new($FullPath, $script:Utf8, $true)
    try {
        $lineNo = 0
        while ($null -ne ($line = $reader.ReadLine())) {
            $lineNo++
            foreach ($rx in $script:SecretRegexes) {
                if ($rx.regex.IsMatch($line)) { $hits.Add([pscustomobject]@{ line = $lineNo; name = $rx.name }) }
            }
        }
    } finally {
        $reader.Dispose()
    }
    return @($hits)
}

function Get-ProjectScan {
    param([string]$SourceDir, [string[]]$ExtraPatterns, [bool]$IncludeMedia)
    $pol = $script:Policy
    $included = [System.Collections.Generic.List[object]]::new()
    $excluded = [System.Collections.Generic.List[object]]::new()
    $violations = [System.Collections.Generic.List[string]]::new()
    $warnings = [System.Collections.Generic.List[string]]::new()
    $stack = [System.Collections.Generic.Stack[string]]::new()
    $stack.Push($SourceDir)
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        foreach ($item in @(Get-ChildItem -LiteralPath $dir -Force | Sort-Object Name)) {
            $rel = Get-RelPath -Root $SourceDir -Full $item.FullName
            if ($item.PSIsContainer) {
                $reason = Get-ExcludeReason -RelPath $rel -Name $item.Name -IsDir $true -ExtraPatterns $ExtraPatterns -IncludeMedia $IncludeMedia
                if ($reason) { $excluded.Add([pscustomobject]@{ path = "$rel/"; bytes = [long]0; reason = $reason }); continue }
                $stack.Push($item.FullName)
                continue
            }
            $reason = Get-ExcludeReason -RelPath $rel -Name $item.Name -IsDir $false -ExtraPatterns $ExtraPatterns -IncludeMedia $IncludeMedia
            if ($reason) { $excluded.Add([pscustomobject]@{ path = $rel; bytes = [long]$item.Length; reason = $reason }); continue }
            $sha = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
            $included.Add([pscustomobject]@{ path = $rel; bytes = [long]$item.Length; sha256 = $sha; fullName = $item.FullName })
            if ([long]$item.Length -gt [long]$pol.limits.warnFileBytes) { $warnings.Add("$rel 有 $(Format-Size ([long]$item.Length))，比较大") }
            if ([long]$item.Length -gt [long]$pol.limits.maxFileBytes) { $violations.Add("$rel 超过单文件上限（$(Format-Size ([long]$item.Length)) > $(Format-Size ([long]$pol.limits.maxFileBytes))）") }
        }
    }
    $sorted = @($included | Sort-Object path)
    foreach ($entry in $sorted) {
        foreach ($h in @(Find-Secrets -FullPath $entry.fullName)) {
            $violations.Add("$($entry.path):$($h.line) 命中「$($h.name)」")
        }
    }
    $total = [long]0
    foreach ($entry in $sorted) { $total += [long]$entry.bytes }
    if ($sorted.Count -eq 0) { $violations.Add('没有可收的文件（全被略过了）') }
    if ($sorted.Count -gt [int]$pol.limits.maxFiles) { $violations.Add("文件数 $($sorted.Count) 超过上限 $($pol.limits.maxFiles)") }
    if ($total -gt [long]$pol.limits.maxProjectBytes) { $violations.Add("总大小 $(Format-Size $total) 超过上限 $(Format-Size ([long]$pol.limits.maxProjectBytes))") }
    return [pscustomobject]@{
        Included   = @($sorted)
        Excluded   = @($excluded | Sort-Object path)
        Violations = @($violations)
        Warnings   = @($warnings)
        TotalBytes = [long]$total
    }
}

function Show-ScanResult($Scan, [string]$Heading = '清点结果') {
    Write-Host "  $Heading：$(@($Scan.Included).Count) 个文件，$(Format-Size ([long]$Scan.TotalBytes))"
    $ex = @($Scan.Excluded)
    if ($ex.Count -gt 0) {
        Write-Host "  略过 $($ex.Count) 项："
        $i = 0
        foreach ($e in $ex) {
            $i++
            if ($i -gt 12) { Write-Host "    …还有 $($ex.Count - 12) 项（会写进 manifest）"; break }
            Write-Host "    - $($e.path)  [$($e.reason)]"
        }
    }
    foreach ($w in @($Scan.Warnings)) { Write-Host "  ! $w" -ForegroundColor Yellow }
    $vs = @($Scan.Violations)
    if ($vs.Count -gt 0) {
        Write-Host "  拦下 $($vs.Count) 项：" -ForegroundColor Red
        foreach ($v in $vs) { Write-Host "    ✗ $v" -ForegroundColor Red }
    }
}

function Test-IsForbiddenSource([string]$Full) {
    $f = $Full.TrimEnd('\', '/').ToLowerInvariant().Replace('/', '\')
    if ($f.Length -eq 0 -or $f -eq '\') { return $true }
    if ($f.Length -eq 2 -and $f.EndsWith(':')) { return $true }
    $repo = $script:RepoRoot.ToLowerInvariant().Replace('/', '\')
    if ($repo.StartsWith($f + '\')) { return $true }
    if ($f.StartsWith($repo + '\') -or $f -eq $repo) { return $true }
    foreach ($x in $script:ForbiddenSources) { if ($f -eq $x.ToLowerInvariant().Replace('/', '\')) { return $true } }
    return $false
}

# ───────────────────────── manifest 与目录 ─────────────────────────

function Get-ManifestFiles {
    $dir = Join-Path $script:RepoRoot 'maid/manifests'
    if (-not (Test-Path -LiteralPath $dir)) { return @() }
    $result = @()
    foreach ($f in @(Get-ChildItem -LiteralPath $dir -Filter '*.json' -File | Sort-Object Name)) {
        $result += (Get-Content -Raw -LiteralPath $f.FullName -Encoding utf8 | ConvertFrom-Json)
    }
    return $result
}

function Update-ReadmeIndex {
    $readmePath = Join-Path $script:RepoRoot 'README.md'
    $text = Get-Content -Raw -LiteralPath $readmePath -Encoding utf8
    $startTag = '<!-- MAID:INDEX:START -->'
    $endTag = '<!-- MAID:INDEX:END -->'
    $s = $text.IndexOf($startTag)
    $e = $text.IndexOf($endTag)
    if ($s -lt 0 -or $e -lt 0 -or $e -lt $s) { throw 'README.md 找不到 MAID:INDEX 标记' }
    $manifests = @(Get-ManifestFiles | Sort-Object { Get-ManifestDate $_ } -Descending)
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add($startTag)
    $lines.Add('| 最近收进 | 项目 | 文件 | 大小 | 版本 |')
    $lines.Add('|---|---|---:|---:|---|')
    if ($manifests.Count -eq 0) { $lines.Add('| — | *收纳间还空着，等第一件东西。* | — | — | — |') }
    foreach ($m in $manifests) {
        $date = (Get-ManifestDate $m).ToString('yyyy-MM-dd', $script:Inv)
        $t = ([string]$m.title).Replace('|', '\|').Replace('[', '\[').Replace(']', '\]')
        $mv = 1
        if ($m.PSObject.Properties.Name -contains 'version' -and $null -ne $m.version) { $mv = [int]$m.version }
        $mt = if ($m.PSObject.Properties.Name -contains 'tag' -and $m.tag) { [string]$m.tag } else { "$($m.slug)-v$mv" }
        $lines.Add("| $date | [$t](projects/$($m.slug)/) | $($m.totals.files) | $(Format-Size ([long]$m.totals.bytes)) | v$mv · ``$mt`` |")
    }
    $lines.Add($endTag)
    $new = $text.Substring(0, $s) + ($lines -join "`n") + $text.Substring($e + $endTag.Length)
    [System.IO.File]::WriteAllText($readmePath, $new, $script:Utf8)
}

# ───────────────────────── GitHub 的手 ─────────────────────────

function Get-GitHubTokenInfo {
    foreach ($name in @('GITHUB_TOKEN', 'GH_TOKEN')) {
        $v = [Environment]::GetEnvironmentVariable($name)
        if (-not [string]::IsNullOrWhiteSpace($v)) { return [pscustomobject]@{ Token = $v.Trim(); Source = $name; Username = '' } }
    }
    $oldGcm = $env:GCM_INTERACTIVE
    $oldPrompt = $env:GIT_TERMINAL_PROMPT
    $env:GCM_INTERACTIVE = 'Never'
    $env:GIT_TERMINAL_PROMPT = '0'
    $old = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $lines = @("protocol=https", "host=github.com", "", "") | & git credential fill 2>$null
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $old
        if ($null -eq $oldGcm) { Remove-Item Env:GCM_INTERACTIVE -ErrorAction SilentlyContinue } else { $env:GCM_INTERACTIVE = $oldGcm }
        if ($null -eq $oldPrompt) { Remove-Item Env:GIT_TERMINAL_PROMPT -ErrorAction SilentlyContinue } else { $env:GIT_TERMINAL_PROMPT = $oldPrompt }
    }
    if ($code -ne 0) { return $null }
    $token = $null
    $username = ''
    foreach ($line in @($lines | ForEach-Object { [string]$_ })) {
        if ($line -match '^password=(.+)$') { $token = $Matches[1].Trim() }
        elseif ($line -match '^username=(.+)$') { $username = $Matches[1].Trim() }
    }
    if ([string]::IsNullOrWhiteSpace($token)) { return $null }
    return [pscustomobject]@{ Token = $token; Source = 'git credential'; Username = $username }
}

function Invoke-GitHubApi {
    param(
        [string]$Method = 'GET',
        [string]$Uri,
        $Body = $null,
        [string]$Token,
        [string]$InFile = '',
        [string]$ContentType = ''
    )
    $headers = @{
        'Accept'               = 'application/vnd.github+json'
        'X-GitHub-Api-Version' = '2022-11-28'
        'User-Agent'           = 'huixi-git-maid'
        'Authorization'        = "Bearer $Token"
    }
    $p = @{ Method = $Method; Uri = $Uri; Headers = $headers; ErrorAction = 'Stop'; TimeoutSec = 120 }
    if ($null -ne $Body) {
        $p['Body'] = [System.Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 10 -Compress))
        $p['ContentType'] = 'application/json; charset=utf-8'
    }
    if ($InFile) {
        $p['InFile'] = $InFile
        if ($ContentType) { $p['ContentType'] = $ContentType }
    }
    return Invoke-RestMethod @p
}

function Get-GitHubErrorInfo($Err) {
    $status = 0
    $msg = [string]$Err.Exception.Message
    try { if ($Err.Exception.Response) { $status = [int]$Err.Exception.Response.StatusCode } } catch { }
    try {
        if ($Err.ErrorDetails -and $Err.ErrorDetails.Message) {
            $j = $Err.ErrorDetails.Message | ConvertFrom-Json
            if ($j -and $j.message) { $msg = [string]$j.message }
        }
    } catch { }
    return [pscustomobject]@{ Status = $status; Message = $msg }
}

function Get-RemoteCoords {
    $r = Get-Git -GitArgs @('remote', 'get-url', 'origin')
    if ($r.Code -ne 0 -or @($r.Output).Count -eq 0) { return $null }
    $url = ([string]$r.Output[0]).Trim()
    if ($url -match 'github\.com[:/](?<owner>[^/]+)/(?<repo>[^/]+?)(?:\.git)?/?$') {
        return [pscustomobject]@{ owner = $Matches['owner']; repo = ($Matches['repo'] -replace '\.git$', ''); url = $url }
    }
    return $null
}

function New-ReleaseNotes($Manifest) {
    $m = $Manifest
    $ver = 1
    if ($m.PSObject.Properties.Name -contains 'version' -and $null -ne $m.version) { $ver = [int]$m.version }
    $kind = if ($m.PSObject.Properties.Name -contains 'kind' -and $m.kind) { [string]$m.kind } else { '收进' }
    $tag = if ($m.PSObject.Properties.Name -contains 'tag' -and $m.tag) { [string]$m.tag } else { "$($m.slug)-v$ver" }
    $lines = @()
    $lines += "**${kind}：$($m.title)（第 $ver 版）**"
    $lines += ""
    $lines += "- 版本：``$tag``（第 $ver 版）"
    if ($m.PSObject.Properties.Name -contains 'changes' -and $null -ne $m.changes) {
        $lines += "- 改动：新增 $($m.changes.added) · 修改 $($m.changes.modified) · 删除 $($m.changes.deleted)"
    }
    $lines += "- 清点：$($m.totals.files) 个文件 · $(Format-Size ([long]$m.totals.bytes))"
    $lines += "- 时间：$((Get-ManifestDate $m).ToString('yyyy-MM-ddTHH:mm:ssZ', $script:Inv))（UTC）"
    $ex = @($m.excluded)
    if ($ex.Count -gt 0) {
        $by = @($ex | Group-Object reason | ForEach-Object { "$($_.Name) $($_.Count) 项" }) -join '；'
        $lines += "- 略过：$($ex.Count) 项（$by）"
    }
    if ($m.notes) { $lines += ""; $lines += [string]$m.notes }
    $lines += ""
    $lines += "指纹与完整清单：``maid/manifests/$($m.slug).json``"
    $lines += "附件 ``$tag.zip`` 是这一版（第 $ver 版）收纳内容的全部文件。"
    return ($lines -join "`n")
}

function Publish-Release {
    param([string]$ReleaseSlug)
    if ($ReleaseSlug -notmatch '^[a-z0-9][a-z0-9._-]{0,79}$') { return [pscustomobject]@{ Ok = $false; Message = "版本名不对劲：$ReleaseSlug" } }
    $manifestPath = Join-Path $script:RepoRoot "maid/manifests/$ReleaseSlug.json"
    if (-not (Test-Path -LiteralPath $manifestPath)) { return [pscustomobject]@{ Ok = $false; Message = "没有这个版本：$ReleaseSlug" } }
    $m = Get-Content -Raw -LiteralPath $manifestPath -Encoding utf8 | ConvertFrom-Json
    $ver = 1
    if ($m.PSObject.Properties.Name -contains 'version' -and $null -ne $m.version) { $ver = [int]$m.version }
    $kind = if ($m.PSObject.Properties.Name -contains 'kind' -and $m.kind) { [string]$m.kind } else { '收进' }
    $tag = if ($m.PSObject.Properties.Name -contains 'tag' -and $m.tag) { [string]$m.tag } else { "$ReleaseSlug-v$ver" }
    $tokenInfo = Get-GitHubTokenInfo
    if (-not $tokenInfo) { return [pscustomobject]@{ Ok = $false; Message = '没有 GitHub 钥匙（先 git credential-manager github login --device）' } }
    $coords = Get-RemoteCoords
    if (-not $coords) { return [pscustomobject]@{ Ok = $false; Message = '读不出 origin 的 GitHub 址' } }
    $apiBase = "https://api.github.com/repos/$($coords.owner)/$($coords.repo)"
    $release = $null
    $created = $false
    $body = [ordered]@{
        tag_name   = $tag
        name       = "${kind}：$($m.title) · v$ver"
        body       = (New-ReleaseNotes -Manifest $m)
        draft      = $false
        prerelease = $false
    }
    try {
        $release = Invoke-GitHubApi -Method POST -Uri "$apiBase/releases" -Body $body -Token $tokenInfo.Token
        $created = $true
    } catch {
        $e0 = Get-GitHubErrorInfo $_
        try {
            $release = Invoke-GitHubApi -Method GET -Uri "$apiBase/releases/tags/$([uri]::EscapeDataString($tag))" -Token $tokenInfo.Token
        } catch {
            return [pscustomobject]@{ Ok = $false; Message = "建 Release 失败：$($e0.Message)" }
        }
    }
    if (-not $created) {
        try {
            $release = Invoke-GitHubApi -Method PATCH -Uri "$apiBase/releases/$($release.id)" -Token $tokenInfo.Token -Body ([ordered]@{ name = $body['name']; body = $body['body'] })
            Write-Host '  Release 说明已刷新'
        } catch {
            $eu = Get-GitHubErrorInfo $_
            Write-Host "  （Release 已存在，说明没刷新：$($eu.Message)）" -ForegroundColor Yellow
        }
    }
    Write-Host "  Release：$($release.html_url)"
    $projectDir = Join-Path $script:RepoRoot "projects/$ReleaseSlug"
    $zip = Join-Path ([System.IO.Path]::GetTempPath()) ("huixi-git-maid-$tag-" + [guid]::NewGuid().ToString('N') + '.zip')
    try {
        [System.IO.Compression.ZipFile]::CreateFromDirectory($projectDir, $zip, [System.IO.Compression.CompressionLevel]::Optimal, $false)
        $assetName = "$tag.zip"
        $have = @(@($release.assets) | Where-Object { $null -ne $_ -and $_.name -eq $assetName })
        if ($have.Count -gt 0) {
            Write-Host "  附件已在：$assetName"
        } else {
            $uploadUrl = ([string]$release.upload_url) -replace '\{.*\}$', ''
            $uri = $uploadUrl + '?name=' + [uri]::EscapeDataString($assetName)
            $null = Invoke-GitHubApi -Method POST -Uri $uri -Token $tokenInfo.Token -InFile $zip -ContentType 'application/zip'
            Write-Host "  附件：$assetName（$(Format-Size ([long](Get-Item -LiteralPath $zip).Length))）"
        }
    } catch {
        $e1 = Get-GitHubErrorInfo $_
        return [pscustomobject]@{ Ok = $false; Message = "Release 建了，但 zip 附件没传上：$($e1.Message)"; Url = [string]$release.html_url }
    } finally {
        if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
    }
    return [pscustomobject]@{ Ok = $true; Message = $(if ($created) { '新建' } else { '已存在' }); Url = [string]$release.html_url }
}

# ───────────────────────── 命令 ─────────────────────────

function Invoke-Wake {
    Write-Host ""
    Write-Host "  洄汐 · Git 上传女仆"
    Write-Host "  ─────────────────────────────────"
    $git = Get-Git -GitArgs @('--version')
    $gv = (($git.Output -join ' ') -replace '^git version ', '')
    Write-Host "  眼睛  git $gv"
    $inRepo = Test-Path -LiteralPath (Join-Path $script:RepoRoot '.git')
    if ($inRepo) {
        Write-Host "  屋子  $($script:RepoRoot)"
        $branch = (Get-Git -GitArgs @('branch', '--show-current')).Output -join ''
        $count = Get-Git -GitArgs @('rev-list', '--count', 'HEAD')
        $n = if ($count.Code -eq 0 -and @($count.Output).Count -gt 0) { $count.Output[0] } else { '0' }
        Write-Host "  架子  分支 $branch · 已有 $n 个提交"
        $coords = Get-RemoteCoords
        if ($coords) { Write-Host "  腿    origin → $($coords.owner)/$($coords.repo)" }
        else { Write-Host "  腿    origin 还没接上 GitHub（跑 connect）" }
    } else {
        Write-Host "  屋子  还没 git init"
    }
    $tokenInfo = Get-GitHubTokenInfo
    $online = $false
    if ($tokenInfo) {
        Write-Host "  钥匙  有（来源：$($tokenInfo.Source)）"
        try {
            $user = Invoke-GitHubApi -Method GET -Uri 'https://api.github.com/user' -Token $tokenInfo.Token
            $online = $true
            Write-Host "  身份  已登录 $($user.login)（id $($user.id)）"
            $coords = Get-RemoteCoords
            if ($coords) {
                try {
                    $ri = Invoke-GitHubApi -Method GET -Uri "https://api.github.com/repos/$($coords.owner)/$($coords.repo)" -Token $tokenInfo.Token
                    $vis = if ($ri.private) { '私有' } else { '公开' }
                    Write-Host "  仓库  $($ri.full_name) · $vis"
                } catch {
                    $e = Get-GitHubErrorInfo $_
                    Write-Host "  仓库  查不到：$($e.Message)"
                }
            }
        } catch {
            $e = Get-GitHubErrorInfo $_
            Write-Host "  身份  钥匙验不过：$($e.Message)" -ForegroundColor Red
        }
    } else {
        Write-Host "  钥匙  还没有（git credential-manager github login --device）"
    }
    $manifests = @(Get-ManifestFiles)
    Write-Host "  收纳  $($manifests.Count) 个项目已收进"
    Write-Host "  ─────────────────────────────────"
    if ($online) { Write-Host "  女仆在。" -ForegroundColor Green }
    else { Write-Host "  女仆半醒：本机手脚齐全，还没拿到 GitHub 的钥匙。" -ForegroundColor Yellow }
    Write-Host ""
}

function Resolve-SourceDir([string]$InputPath) {
    if ([string]::IsNullOrWhiteSpace($InputPath)) { Fail '要给我一个项目文件夹：scan|upload <文件夹>' }
    if (-not (Test-Path -LiteralPath $InputPath -PathType Container)) { Fail "找不到文件夹：$InputPath" }
    return (Resolve-Path -LiteralPath $InputPath).Path
}

function Invoke-Scan {
    $src = Resolve-SourceDir $Path
    if (Test-IsForbiddenSource -Full $src) { Fail '这个文件夹不收：它是系统盘根目录、用户主目录，或者是女仆自己的屋子（或它的上级目录）。' }
    Write-Host ""
    Write-Host "  洄汐 · 只看不收「$(Split-Path -Leaf $src)」"
    $scan = Get-ProjectScan -SourceDir $src -ExtraPatterns $Exclude -IncludeMedia ([bool]$WithMedia)
    Show-ScanResult -Scan $scan
    if (@($scan.Violations).Count -gt 0) { exit 1 }
    Write-Host "  （只是看一眼，什么都没写。）"
}

function Invoke-Upload {
    $src = Resolve-SourceDir $Path
    if (Test-IsForbiddenSource -Full $src) { Fail '这个文件夹不收：它是系统盘根目录、用户主目录，或者是女仆自己的屋子（或它的上级目录）。' }
    $leaf = Split-Path -Leaf $src
    $nameSlug = $Slug
    if ([string]::IsNullOrWhiteSpace($nameSlug)) {
        $nameSlug = ($leaf.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-')
        if (-not $nameSlug) { Fail '文件夹名不是英文，给我一个 -Slug（小写英文短名，比如 2026-12-25-xxx）' }
    }
    $nameSlug = $nameSlug.Trim().ToLowerInvariant()
    if ($nameSlug -notmatch '^[a-z0-9][a-z0-9._-]{0,79}$') { Fail 'slug 只能用小写字母、数字、点、下划线、连字符，最长 80，且以字母或数字开头' }
    $signName = ([string]$Sign).Trim()
    if ([string]::IsNullOrWhiteSpace($signName) -or $signName -match '[\r\n<>]') { Fail '署名不能为空，也不能带换行或尖括号' }
    $projectRel = "projects/$nameSlug"
    $projectDir = Join-Path $script:RepoRoot $projectRel
    $manifestJsonRel = "maid/manifests/$nameSlug.json"
    $manifestShaRel = "maid/manifests/$nameSlug.sha256"
    $manifestJsonFull = Join-Path $script:RepoRoot $manifestJsonRel
    $manifestShaFull = Join-Path $script:RepoRoot $manifestShaRel

    # 同一个 slug 的第 1 次是「收进」v1；之后每次有真实改动就是「续收」v2、v3……
    $prevManifest = $null
    $prevVersion = 0
    if (Test-Path -LiteralPath $manifestJsonFull -PathType Leaf) {
        try { $prevManifest = Get-Content -Raw -LiteralPath $manifestJsonFull -Encoding utf8 | ConvertFrom-Json }
        catch { Fail "旧的 manifest 读不出来：$($_.Exception.Message)" }
        if ($null -eq $prevManifest) { Fail '旧的 manifest 是空的；先跑 check 查清楚。' }
        $prevVersion = if ($prevManifest.PSObject.Properties.Name -contains 'version' -and $null -ne $prevManifest.version) { [int]$prevManifest.version } else { 1 }
    }
    if ($prevManifest) {
        if (-not (Test-Path -LiteralPath $projectDir -PathType Container)) { Fail "「$nameSlug」的 manifest 在，但 $projectRel 不在；先跑 check 查清楚。" }
    } elseif (Test-Path -LiteralPath $projectDir) {
        Fail "$projectRel 已经存在，但没有 manifest；先跑 check 查清楚，我不在来历不明的东西上续收。"
    }
    $version = $prevVersion + 1
    $kind = if ($prevManifest) { '续收' } else { '收进' }
    $tag = "$nameSlug-v$version"

    # Title / Notes：这次没给就沿用上一版（首版沿用文件夹名 / 空说明）。
    if ($script:TitleGiven -and -not [string]::IsNullOrWhiteSpace($Title)) { $nameTitle = $Title.Trim() }
    elseif ($prevManifest) { $nameTitle = [string]$prevManifest.title }
    else { $nameTitle = $leaf }
    $nameTitle = $nameTitle -replace '[\r\n]+', ' '
    if ($script:NotesGiven) { $nameNotes = ([string]$Notes).Trim() }
    elseif ($prevManifest -and $prevManifest.PSObject.Properties.Name -contains 'notes') { $nameNotes = [string]$prevManifest.notes }
    else { $nameNotes = '' }

    Write-Host ""
    $verNote = if ($prevManifest) { "（续收 · 第 $version 版）" } else { '' }
    Write-Host "  洄汐 · 清点「$nameTitle」$verNote"
    $scan = Get-ProjectScan -SourceDir $src -ExtraPatterns $Exclude -IncludeMedia ([bool]$WithMedia)
    Show-ScanResult -Scan $scan
    if (@($scan.Violations).Count -gt 0) { Write-Host ""; Fail '清点没过，什么都没动。把上面拦下的东西处理掉再叫我。' }

    # 和上一版逐个文件比：新增 / 修改 / 删除
    $prevHashes = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
    if ($prevManifest) { foreach ($pf in @($prevManifest.files)) { $prevHashes[[string]$pf.path] = [string]$pf.sha256 } }
    $newSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    $added = [System.Collections.Generic.List[string]]::new()
    $modified = [System.Collections.Generic.List[string]]::new()
    $deleted = [System.Collections.Generic.List[string]]::new()
    foreach ($entry in @($scan.Included)) {
        $rel = [string]$entry.path
        $null = $newSet.Add($rel)
        if (-not $prevHashes.ContainsKey($rel)) { $added.Add($rel); continue }
        if ([string]$prevHashes[$rel] -ne [string]$entry.sha256) { $modified.Add($rel) }
    }
    foreach ($rel in @($prevHashes.Keys)) { if (-not $newSet.Contains($rel)) { $deleted.Add($rel) } }
    $added = @($added | Sort-Object)
    $modified = @($modified | Sort-Object)
    $deleted = @($deleted | Sort-Object)
    $changeTotal = $added.Count + $modified.Count + $deleted.Count
    if ($prevManifest -and $changeTotal -eq 0) {
        Fail "和上一版一模一样（新增 0 · 修改 0 · 删除 0）；没有真实改动，这次不收，也不会产生提交。"
    }

    $now = [DateTimeOffset]::UtcNow
    $files = [System.Collections.Generic.List[object]]::new()
    $head = ''
    $stageDir = Join-Path ([System.IO.Path]::GetTempPath()) ("huixi-git-maid-stage-" + [guid]::NewGuid().ToString('N'))
    $backupDir = Join-Path ([System.IO.Path]::GetTempPath()) ("huixi-git-maid-backup-" + [guid]::NewGuid().ToString('N'))
    $readmeFull = Join-Path $script:RepoRoot 'README.md'
    $prevReadme = Get-Content -Raw -LiteralPath $readmeFull -Encoding utf8
    $prevManifestJson = if (Test-Path -LiteralPath $manifestJsonFull) { Get-Content -Raw -LiteralPath $manifestJsonFull -Encoding utf8 } else { $null }
    $prevManifestSha = if (Test-Path -LiteralPath $manifestShaFull) { Get-Content -Raw -LiteralPath $manifestShaFull -Encoding utf8 } else { $null }
    $prevHeadResult = Get-Git -GitArgs @('rev-parse', '--verify', 'HEAD')
    $prevHead = if ($prevHeadResult.Code -eq 0 -and @($prevHeadResult.Output).Count -gt 0) { [string]$prevHeadResult.Output[0] } else { '' }
    $commitMade = $false
    $touched = $false
    $errMsg = ''
    try {
        if ((Get-Git -GitArgs @('rev-parse', '-q', '--verify', "refs/tags/$tag")).Code -eq 0) { throw "tag $tag 已经存在；账和 tag 对不上，先查清楚再来续收。" }

        # 1) 先在临时目录里搭好新快照，逐个复核字节与哈希
        $null = New-Item -ItemType Directory -Path $stageDir -Force
        foreach ($entry in @($scan.Included)) {
            $dest = Join-Path $stageDir $entry.path
            $parent = Split-Path -Parent $dest
            if ($parent -and -not (Test-Path -LiteralPath $parent)) { $null = New-Item -ItemType Directory -Path $parent -Force }
            Copy-Item -LiteralPath $entry.fullName -Destination $dest -Force
            $copiedItem = Get-Item -LiteralPath $dest
            $copiedHash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash.ToLowerInvariant()
            if ([long]$copiedItem.Length -ne [long]$entry.bytes -or $copiedHash -ne [string]$entry.sha256) {
                throw "复制后校验不一致：$($entry.path)"
            }
            $files.Add([pscustomobject][ordered]@{ path = [string]$entry.path; bytes = [long]$entry.bytes; sha256 = [string]$copiedHash })
        }

        # 2) 新的 manifest（带 version / tag / kind / changes）与 .sha256
        $manifest = [ordered]@{
            schema   = 2
            slug     = $nameSlug
            version  = $version
            tag      = $tag
            kind     = $kind
            title    = $nameTitle
            packedAt = $now.ToString('yyyy-MM-ddTHH:mm:ssZ', $script:Inv)
            packedBy = '洄汐'
            notes    = $nameNotes
            totals   = [ordered]@{ files = $files.Count; bytes = [long]$scan.TotalBytes }
            changes  = [ordered]@{
                added         = $added.Count
                modified      = $modified.Count
                deleted       = $deleted.Count
                addedPaths    = @($added)
                modifiedPaths = @($modified)
                deletedPaths  = @($deleted)
            }
            excluded = @(@($scan.Excluded) | ForEach-Object { [ordered]@{ path = [string]$_.path; reason = [string]$_.reason } })
            files    = @($files)
        }
        $manifestJsonText = ($manifest | ConvertTo-Json -Depth 10) + "`n"
        $shaLines = @($files | ForEach-Object { "$($_.sha256)  $($_.path)" })
        $manifestShaText = ($shaLines -join "`n") + "`n"

        # 3) 旧的快照先备份（仅续收时存在）；之后任何一步失败都能原样放回
        if (Test-Path -LiteralPath $projectDir) { Copy-Item -LiteralPath $projectDir -Destination $backupDir -Recurse -Force }
        $touched = $true

        # 4) 换上新快照：旧版仍在 git 历史与旧 tag 里
        if (Test-Path -LiteralPath $projectDir) { Remove-Item -LiteralPath $projectDir -Recurse -Force }
        $null = New-Item -ItemType Directory -Path (Split-Path -Parent $projectDir) -Force
        Move-Item -LiteralPath $stageDir -Destination $projectDir
        $null = New-Item -ItemType Directory -Path (Split-Path -Parent $manifestJsonFull) -Force
        [System.IO.File]::WriteAllText($manifestJsonFull, $manifestJsonText, $script:Utf8)
        [System.IO.File]::WriteAllText($manifestShaFull, $manifestShaText, $script:Utf8)
        Update-ReadmeIndex
        Invoke-Git -GitArgs @('add', '--', $projectRel, $manifestJsonRel, $manifestShaRel, 'README.md') -Quiet
        $commitBody = "版本 $tag（第 $version 版）· 新增 $($added.Count) · 修改 $($modified.Count) · 删除 $($deleted.Count) · $($files.Count) 个文件 · $(Format-Size ([long]$scan.TotalBytes))"
        Invoke-Git -GitArgs @('-c', "user.name=$signName", 'commit', '-m', "${kind}：$nameTitle", '-m', $commitBody) -Quiet
        $commitMade = $true
        $head = [string](Get-Git -GitArgs @('rev-parse', '--short', 'HEAD')).Output[0]
        Invoke-Git -GitArgs @('-c', "user.name=$signName", 'tag', '-a', $tag, '-m', "${kind}：$nameTitle（第 $version 版）") -Quiet
        $commitMade = $false
    } catch {
        $errMsg = $_.Exception.Message
        if ($touched -or $commitMade) {
            try {
                if ($commitMade) {
                    if ($prevHead) { $null = & git -C $script:RepoRoot reset -q --soft $prevHead 2>$null }
                    else { $null = & git -C $script:RepoRoot update-ref -d HEAD 2>$null }
                    $commitMade = $false
                }
                if (Test-Path -LiteralPath $projectDir) { Remove-Item -LiteralPath $projectDir -Recurse -Force }
                if (Test-Path -LiteralPath $backupDir) { Move-Item -LiteralPath $backupDir -Destination $projectDir }
                if ($null -ne $prevManifestJson) { [System.IO.File]::WriteAllText($manifestJsonFull, $prevManifestJson, $script:Utf8) }
                elseif (Test-Path -LiteralPath $manifestJsonFull) { Remove-Item -LiteralPath $manifestJsonFull -Force }
                if ($null -ne $prevManifestSha) { [System.IO.File]::WriteAllText($manifestShaFull, $prevManifestSha, $script:Utf8) }
                elseif (Test-Path -LiteralPath $manifestShaFull) { Remove-Item -LiteralPath $manifestShaFull -Force }
                [System.IO.File]::WriteAllText($readmeFull, $prevReadme, $script:Utf8)
                if ($prevHead) { $null = & git -C $script:RepoRoot reset -q -- $projectRel $manifestJsonRel $manifestShaRel README.md 2>$null }
                else { $null = & git -C $script:RepoRoot read-tree --empty 2>$null }
            } catch {
                Write-Host "  ! 回滚时又出错，请人工检查：$($_.Exception.Message)" -ForegroundColor Yellow
            }
        }
        foreach ($tmp in @($stageDir, $backupDir)) {
            if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
        }
        Fail "打包时出错，已撤掉这次的东西：$errMsg"
    } finally {
        foreach ($tmp in @($stageDir, $backupDir)) {
            if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
    Write-Host ""
    Write-Ok "已$kind $projectRel（第 $version 版）：$($files.Count) 个文件 · $(Format-Size ([long]$scan.TotalBytes))"
    Write-Host "    commit $head · tag $tag"
    if ($prevManifest) { Write-Host "    改动：新增 $($added.Count) · 修改 $($modified.Count) · 删除 $($deleted.Count)" }

    if ($NoPush) { Write-Host "    （-NoPush：只收到本地）"; Write-Host ""; return }

    $pr = Get-Git -GitArgs @('push', '--follow-tags', 'origin', 'main')
    foreach ($line in $pr.Output) { if ($line) { Write-Host "    $line" } }
    if ($pr.Code -ne 0) { Write-Host ""; Fail "已在本地提交并打好 tag，但没推上去。修好钥匙后运行：pwsh -File tools/maid.ps1 push（commit $head）" }

    $tagUrl = ''
    $releaseOk = $false
    if ($SkipRelease) {
        Write-Host "    （-SkipRelease：Release 没发）"
    } else {
        $coords = Get-RemoteCoords
        if (-not $coords) { Fail '推上去了，但 origin 不是 GitHub 仓库，没法发 Release。' }
        $rr = Publish-Release -ReleaseSlug $nameSlug
        if (-not $rr.Ok) { Fail "已经推上去了（commit $head，tag $tag），但 Release 没发成：$($rr.Message)。修好后运行：pwsh -File tools/maid.ps1 release $nameSlug" }
        $tagUrl = [string]$rr.Url
        $releaseOk = $true
    }

    Write-Host ""
    Write-Host "  ── 回执 ─────────────────────────────"
    Write-Host "  ${kind}：$nameTitle（第 $version 版）"
    Write-Host "  版本：$tag（tag）"
    Write-Host "  提交：$head（署名 $signName）"
    if ($prevManifest) { Write-Host "  改动：新增 $($added.Count) · 修改 $($modified.Count) · 删除 $($deleted.Count)" }
    Write-Host "  文件：$($files.Count) 个 · $(Format-Size ([long]$scan.TotalBytes))"
    $ex = @($scan.Excluded)
    if ($ex.Count -eq 0) { Write-Host "  略过：无" }
    elseif ($ex.Count -le 3) {
        $parts = @($ex | ForEach-Object { "$($_.path)（$($_.reason)）" }) -join '、'
        Write-Host "  略过：$($ex.Count) 项 — $parts"
    } else {
        $by = @($ex | Group-Object reason | ForEach-Object { "$($_.Name) $($_.Count) 项" }) -join '、'
        Write-Host "  略过：$($ex.Count) 项（$by；名单在 manifest）"
    }
    Write-Host "  指纹：maid/manifests/$nameSlug.json"
    if ($releaseOk) { Write-Host "  Release：$tagUrl" }
    Write-Host "  ────────────────────────────────────"
    Write-Host ""
}

function Invoke-Push {
    if (-not (Get-RemoteCoords)) { Fail 'origin 还没接上 GitHub（先跑 connect）' }
    $r = Get-Git -GitArgs @('push', '--follow-tags', 'origin', 'main')
    foreach ($line in $r.Output) { if ($line) { Write-Host "    $line" } }
    if ($r.Code -ne 0) { Fail '没推上去。' }
    Write-Ok '推上去了。'
}

function Invoke-Release {
    $relSlug = if ($Slug) { $Slug } else { $Path }
    if (-not $relSlug) { Fail 'release 要给版本名：pwsh -File tools/maid.ps1 release <slug>' }
    $relSlug = $relSlug.Trim().ToLowerInvariant()
    $manifestPath = Join-Path $script:RepoRoot "maid/manifests/$relSlug.json"
    if (-not (Test-Path -LiteralPath $manifestPath) -and $relSlug -match '^(.+)-v(\d+)$') {
        $baseSlug = $Matches[1]
        $wantVersion = [int]$Matches[2]
        $baseManifestPath = Join-Path $script:RepoRoot "maid/manifests/$baseSlug.json"
        if (Test-Path -LiteralPath $baseManifestPath) {
            $bm = Get-Content -Raw -LiteralPath $baseManifestPath -Encoding utf8 | ConvertFrom-Json
            $latestVersion = if ($bm.PSObject.Properties.Name -contains 'version' -and $null -ne $bm.version) { [int]$bm.version } else { 1 }
            if ($wantVersion -ne $latestVersion) { Fail "release 只补发最新版（当前 v$latestVersion）；旧版的 Release 请到 GitHub 页面处理。" }
            $relSlug = $baseSlug
        }
    }
    $res = Publish-Release -ReleaseSlug $relSlug
    if (-not $res.Ok) { Fail $res.Message }
    Write-Ok "Release 就绪：$($res.Url)"
}

function Invoke-List {
    $manifests = @(Get-ManifestFiles | Sort-Object { Get-ManifestDate $_ } -Descending)
    if ($manifests.Count -eq 0) { Write-Host '  收纳间还空着。'; return }
    Write-Host ''
    Write-Host '  收纳间：'
    foreach ($m in $manifests) {
        $date = (Get-ManifestDate $m).ToString('yyyy-MM-dd', $script:Inv)
        $mv = 1
        if ($m.PSObject.Properties.Name -contains 'version' -and $null -ne $m.version) { $mv = [int]$m.version }
        Write-Host ("    · $date  $($m.title)  [$($m.slug)]  v$mv  $($m.totals.files) 个文件 · $(Format-Size ([long]$m.totals.bytes))")
    }
    Write-Host ''
}

function Invoke-Check {
    Write-Host ""
    Write-Host "  洄汐 · 核对收纳间"
    $manifests = @(Get-ManifestFiles)
    $problems = [System.Collections.Generic.List[string]]::new()
    $expected = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $seen = @{}
    $totalFiles = 0
    $totalBytes = [long]0
    foreach ($m in $manifests) {
        $checkSlug = [string]$m.slug
        if ($seen.ContainsKey($checkSlug)) { $problems.Add("重复的 manifest：$checkSlug"); continue }
        $seen[$checkSlug] = $true
        $projectDir = Join-Path $script:RepoRoot "projects/$checkSlug"
        if (-not (Test-Path -LiteralPath $projectDir -PathType Container)) { $problems.Add("${checkSlug}：projects/$checkSlug 不在"); continue }
        foreach ($f in @($m.files)) {
            $rel = [string]$f.path
            if ($rel -match '(^/|^[A-Za-z]:|(^|/)\.\.(/|$))') { $problems.Add("${checkSlug}：路径不老实 $rel"); continue }
            $full = Join-Path $projectDir $rel
            $null = $expected.Add("projects/$checkSlug/$rel")
            if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { $problems.Add("${checkSlug}：少了一件 $rel"); continue }
            $fi = Get-Item -LiteralPath $full
            if ([long]$fi.Length -ne [long]$f.bytes) { $problems.Add("${checkSlug}：大小对不上 $rel（$($fi.Length) ≠ $($f.bytes)）"); continue }
            $hash = (Get-FileHash -LiteralPath $full -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($hash -ne [string]$f.sha256) { $problems.Add("${checkSlug}：指纹对不上 $rel") }
            foreach ($h in @(Find-Secrets -FullPath $full)) { $problems.Add("${checkSlug}：${rel}:$($h.line) 命中「$($h.name)」") }
        }
        if (@($m.files).Count -ne [int]$m.totals.files) { $problems.Add("${checkSlug}：manifest 合计文件数不对（列了 $(@($m.files).Count)，写着 $($m.totals.files)）") }
        $sumBytes = [long]0
        foreach ($f in @($m.files)) { $sumBytes += [long]$f.bytes }
        if ($sumBytes -ne [long]$m.totals.bytes) { $problems.Add("${checkSlug}：manifest 合计字节不对") }
        $totalFiles += [int]$m.totals.files
        $totalBytes += [long]$m.totals.bytes
    }
    $projectsDir = Join-Path $script:RepoRoot 'projects'
    if (Test-Path -LiteralPath $projectsDir) {
        $stack = [System.Collections.Generic.Stack[string]]::new()
        $stack.Push($projectsDir)
        while ($stack.Count -gt 0) {
            $d = $stack.Pop()
            foreach ($item in @(Get-ChildItem -LiteralPath $d -Force)) {
                if ($item.PSIsContainer) { $stack.Push($item.FullName) }
                else {
                    $rel = Get-RelPath -Root $script:RepoRoot -Full $item.FullName
                    if (-not $expected.Contains($rel)) { $problems.Add("多出来没人认领的文件：$rel") }
                }
            }
        }
    }
    if ($problems.Count -gt 0) {
        Write-Host "  没对上 $($problems.Count) 处：" -ForegroundColor Red
        foreach ($p in $problems) { Write-Host "    ✗ $p" -ForegroundColor Red }
        exit 1
    }
    Write-Ok "核对通过：$($manifests.Count) 个项目 · $totalFiles 个文件 · $(Format-Size $totalBytes)"
}

function Invoke-Connect {
    $tokenInfo = Get-GitHubTokenInfo
    if (-not $tokenInfo) { Fail '还没有 GitHub 钥匙。先运行：git credential-manager github login --device' }
    $token = $tokenInfo.Token
    try { $user = Invoke-GitHubApi -Method GET -Uri 'https://api.github.com/user' -Token $token }
    catch { $e = Get-GitHubErrorInfo $_; Fail "钥匙验不过：$($e.Message)" }
    $login = [string]$user.login
    $uid = [long]$user.id
    Write-Host "  钥匙：$login（id $uid），来源 $($tokenInfo.Source)"
    $repo = $RepoName.Trim()
    if ($repo -notmatch '^[A-Za-z0-9._-]{1,100}$') { Fail '仓库名只能用字母、数字、点、下划线、连字符' }
    $isPrivate = -not [bool]$Public
    $info = $null
    $exists = $false
    try { $info = Invoke-GitHubApi -Method GET -Uri "https://api.github.com/repos/$login/$repo" -Token $token; $exists = $true }
    catch { $e = Get-GitHubErrorInfo $_; if ($e.Status -ne 404) { Fail "查仓库失败：$($e.Message)" } }
    if (-not $exists) {
        try {
            $created = Invoke-GitHubApi -Method POST -Uri 'https://api.github.com/user/repos' -Token $token -Body ([ordered]@{
                name        = $repo
                private     = $isPrivate
                description = '洄汐的收纳间 — 给 DeepSeek Harness（DSH）用的 Git 上传女仆模式'
                has_issues  = $true
                has_wiki    = $false
                auto_init   = $false
            })
        } catch { $e = Get-GitHubErrorInfo $_; Fail "建仓库失败：$($e.Message)" }
        $vis = if ($created.private) { '私有' } else { '公开' }
        Write-Host "  新开了一间：$($created.full_name)（$vis）"
        $info = $created
    } else {
        $vis = if ($info.private) { '私有' } else { '公开' }
        Write-Host "  找到已有的：$($info.full_name)（$vis）"
        if ([bool]$info.private -ne $isPrivate) { Write-Host "  注意：它现在是$vis；我没有替你改可见性。" -ForegroundColor Yellow }
    }
    # 文件夹可能还没 git init。connect 把屋子架起来，并把开张分支叫 main。
    if (-not (Test-Path -LiteralPath (Join-Path $script:RepoRoot '.git'))) {
        Invoke-Git -GitArgs @('init', '-b', 'main') -Quiet
        Write-Host '  屋子：git init -b main'
    }
    $head = Get-Git -GitArgs @('rev-parse', '--verify', 'HEAD')
    $branch = (Get-Git -GitArgs @('branch', '--show-current')).Output -join ''
    if ($head.Code -ne 0) {
        if ($branch -ne 'main') {
            Invoke-Git -GitArgs @('symbolic-ref', 'HEAD', 'refs/heads/main') -Quiet
            Write-Host "  分支：$branch → main"
        }
    } elseif ($branch -ne 'main') {
        Fail "当前分支是 '$branch'，不是 main。请先切到 main 再 connect（我没有动已有历史）。"
    }

    $remote = "https://github.com/$login/$repo.git"
    $cur = Get-Git -GitArgs @('remote', 'get-url', 'origin')
    if ($cur.Code -eq 0 -and @($cur.Output).Count -gt 0 -and $cur.Output[0]) {
        if ($cur.Output[0] -ne $remote) { Invoke-Git -GitArgs @('remote', 'set-url', 'origin', $remote) -Quiet; Write-Host "  origin → $remote" }
    } else {
        Invoke-Git -GitArgs @('remote', 'add', 'origin', $remote) -Quiet
        Write-Host "  origin → $remote"
    }
    Invoke-Git -GitArgs @('config', 'user.name', '洄汐') -Quiet
    Invoke-Git -GitArgs @('config', 'user.email', "$uid+$login@users.noreply.github.com") -Quiet
    Write-Host "  署名：洄汐 <$uid+$login@users.noreply.github.com>"
    if ($head.Code -ne 0) {
        $candidates = @('README.md', 'MAID.md', 'LICENSE', 'SECURITY.md', '.gitignore', '.gitattributes', 'tools', 'tests', '.github', 'projects', 'maid')
        $tracked = @($candidates | Where-Object { Test-Path -LiteralPath (Join-Path $script:RepoRoot $_) })
        if ($tracked.Count -eq 0) { Fail '这个文件夹里没有能开张的文件。' }
        Invoke-Git -GitArgs (@('add', '--') + $tracked) -Quiet
        Invoke-Git -GitArgs @('commit', '-m', '开张：洄汐的收纳间', '-m', '给 DeepSeek Harness（DSH）用的上传女仆模式。规矩在 MAID.md，家什在 tools/。') -Quiet
        Write-Host "  开张提交：$([string](Get-Git -GitArgs @('rev-parse', '--short', 'HEAD')).Output[0])"
    }
    $push = Get-Git -GitArgs @('push', '-u', 'origin', 'main')
    foreach ($line in $push.Output) { if ($line) { Write-Host "    $line" } }
    if ($push.Code -ne 0) { Fail '推不上去。可能是远端已有内容，或钥匙没有写权限。' }
    Write-Ok "接上了：https://github.com/$login/$repo"
}

try {
    switch ($Command) {
        'wake'    { Invoke-Wake }
        'scan'    { Invoke-Scan }
        'upload'  { Invoke-Upload }
        'push'    { Invoke-Push }
        'release' { Invoke-Release }
        'check'   { Invoke-Check }
        'list'    { Invoke-List }
        'connect' { Invoke-Connect }
    }
} catch {
    Write-Host ""
    Write-Host "  ✗ $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
