#!/usr/bin/env pwsh
# 女仆的规矩自测：全部在临时副本里跑，不碰真仓库、不连 GitHub。
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch { }

$repoRoot = Split-Path -Parent $PSScriptRoot
$script:tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("git-maid-tests-" + [guid]::NewGuid().ToString('N'))
$script:workRepo = Join-Path $script:tmpRoot 'repo'
$script:bare = Join-Path $script:tmpRoot 'remote.git'
$script:passes = 0
$script:failures = 0

function Assert-True([bool]$Condition, [string]$Name) {
    if ($Condition) { $script:passes++; Write-Host "  ok   $Name" }
    else { $script:failures++; Write-Host "  FAIL $Name" -ForegroundColor Red }
}

function Run-Maid {
    param([string[]]$MaidArgs)
    $lines = & pwsh -NoProfile -File (Join-Path $script:workRepo 'tools/maid.ps1') @MaidArgs 2>&1
    return [pscustomobject]@{ Code = [int]$LASTEXITCODE; Text = (@($lines | ForEach-Object { [string]$_ }) -join "`n") }
}

function Git-At {
    param([string]$Where, [string[]]$GitArgs)
    $out = & git -C $Where @GitArgs 2>&1
    return [pscustomobject]@{ Code = [int]$LASTEXITCODE; Text = (@($out | ForEach-Object { [string]$_ }) -join "`n").Trim() }
}

try {
    Write-Host "== 准备临时副本 =="
    $null = New-Item -ItemType Directory -Path $script:workRepo -Force
    foreach ($item in @('README.md', 'MAID.md', '.gitignore', '.gitattributes')) {
        Copy-Item -LiteralPath (Join-Path $repoRoot $item) -Destination (Join-Path $script:workRepo $item)
    }
    Copy-Item -LiteralPath (Join-Path $repoRoot 'tools') -Destination (Join-Path $script:workRepo 'tools') -Recurse
    Copy-Item -LiteralPath (Join-Path $repoRoot '.github') -Destination (Join-Path $script:workRepo '.github') -Recurse
    # 故意不预建 projects/ 与 maid/manifests/：空库应当能 check，第一次 upload 应当自己把目录建起来。

    $g = Git-At $script:workRepo @('init', '-b', 'main')
    if ($g.Code -ne 0) { throw "git init: $($g.Text)" }
    $null = Git-At $script:workRepo @('config', 'user.name', 'Test Maid')
    $null = Git-At $script:workRepo @('config', 'user.email', 'test@example.invalid')
    $null = Git-At $script:workRepo @('add', '--', 'README.md', 'MAID.md', '.gitignore', '.gitattributes', 'tools', '.github')
    $c = Git-At $script:workRepo @('commit', '-m', 'init')
    if ($c.Code -ne 0) { throw "git commit: $($c.Text)" }
    $g = Git-At $script:tmpRoot @('init', '--bare', $script:bare)
    if ($g.Code -ne 0) { throw "git init bare: $($g.Text)" }
    $null = Git-At $script:workRepo @('remote', 'add', 'origin', $script:bare)
    $p = Git-At $script:workRepo @('push', '-u', 'origin', 'main')
    if ($p.Code -ne 0) { throw "git push: $($p.Text)" }

    Write-Host "== 情景零：空库可用；自己的屋子不收 =="
    $emptyCheck = Run-Maid @('check')
    Assert-True ($emptyCheck.Code -eq 0) "空库 check 通过：$($emptyCheck.Code)"
    Assert-True ($emptyCheck.Text -match '0 个项目') '空库 check 报告 0 个项目'
    $selfScan = Run-Maid @('scan', $script:workRepo)
    Assert-True ($selfScan.Code -ne 0) '不收女仆自己的屋子'
    Assert-True ($selfScan.Text -match '不收') '说清这个文件夹不收'

    Write-Host "== 情景一：正常收进（略过规则生效）=="
    $fx = Join-Path $script:tmpRoot 'fixture-hello'
    $null = New-Item -ItemType Directory -Path (Join-Path $fx 'sub'), (Join-Path $fx 'node_modules/pkg'), (Join-Path $fx '03-内容采集') -Force
    [IO.File]::WriteAllText((Join-Path $fx 'notes.md'), "# 你好`n`n这是测试。`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $fx 'sub/data.txt'), "data`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $fx '.env'), "FAKE=1`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $fx 'node_modules/pkg/index.js'), "module.exports = 1;`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $fx 'clip.mp4'), "not really a video`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $fx '03-内容采集/raw.md'), "raw`n", [Text.UTF8Encoding]::new($false))

    $scan = Run-Maid @('scan', $fx, '-Exclude', '03-内容采集')
    Assert-True ($scan.Code -eq 0) 'scan 退出码 0'
    Assert-True ($scan.Text -match '2 个文件') 'scan 只算可收的 2 个文件'
    Assert-True ($scan.Text -match '\.env') 'scan 报告 .env 被略过'
    Assert-True ($scan.Text -match 'node_modules/') 'scan 报告 node_modules/ 被略过'
    Assert-True ($scan.Text -match 'clip\.mp4') 'scan 报告 clip.mp4 被略过'
    $st = Git-At $script:workRepo @('status', '--porcelain')
    Assert-True ($st.Text -eq '') 'scan 不写任何文件（工作树干净）'

    $up = Run-Maid @('upload', $fx, '-Slug', '2026-12-25-hello', '-Title', '测试 · 你好', '-Notes', '第一件', '-Exclude', '03-内容采集', '-SkipRelease')
    Assert-True ($up.Code -eq 0) "upload 退出码 0：$($up.Code)"
    if ($up.Code -ne 0) { Write-Host $up.Text }
    Assert-True ($up.Text -match '回执') '给了回执'
    Assert-True ($up.Text -match '指纹：maid/manifests/2026-12-25-hello\.json') '回执里带指纹路径'
    $pd = Join-Path $script:workRepo 'projects/2026-12-25-hello'
    Assert-True (Test-Path -LiteralPath (Join-Path $pd 'notes.md')) 'notes.md 收进来了'
    Assert-True (Test-Path -LiteralPath (Join-Path $pd 'sub/data.txt')) 'sub/data.txt 收进来了（保持相对路径）'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $pd '.env'))) '.env 没进来'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $pd 'node_modules'))) 'node_modules 没进来'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $pd 'clip.mp4'))) 'clip.mp4 默认没进来'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $pd '03-内容采集'))) '-Exclude 的目录没进来'
    $mf = Get-Content -Raw -LiteralPath (Join-Path $script:workRepo 'maid/manifests/2026-12-25-hello.json') -Encoding utf8 | ConvertFrom-Json
    Assert-True (@($mf.files).Count -eq 2) 'manifest 列了 2 个文件'
    Assert-True ([int]$mf.totals.files -eq 2) 'manifest 合计文件数 2'
    $realBytes = (Get-Item -LiteralPath (Join-Path $pd 'notes.md')).Length + (Get-Item -LiteralPath (Join-Path $pd 'sub/data.txt')).Length
    Assert-True ([long]$mf.totals.bytes -eq [long]$realBytes) 'manifest 合计字节数对'
    Assert-True (@($mf.excluded).Count -ge 4) 'manifest 记下了略过名单'
    Assert-True (($mf.files | Where-Object { $_.path -eq 'notes.md' }).sha256 -eq (Get-FileHash -LiteralPath (Join-Path $pd 'notes.md') -Algorithm SHA256).Hash.ToLowerInvariant()) 'manifest 的 SHA-256 对得上'
    $shaText = Get-Content -Raw -LiteralPath (Join-Path $script:workRepo 'maid/manifests/2026-12-25-hello.sha256') -Encoding utf8
    Assert-True ($shaText -match 'notes\.md') '.sha256 里有 notes.md'
    Assert-True ([int]$mf.version -eq 1) 'manifest 记了第 1 版'
    Assert-True ($mf.tag -eq '2026-12-25-hello-v1') 'manifest 记了 v1 的 tag'
    Assert-True ($mf.kind -eq '收进') 'manifest 记了收进'
    Assert-True ([int]$mf.changes.added -eq 2 -and [int]$mf.changes.modified -eq 0 -and [int]$mf.changes.deleted -eq 0) '首版改动 = 全部新增'
    Assert-True ($up.Text -match '2026-12-25-hello-v1') '回执写明版本 tag'

    $subj = Git-At $script:workRepo @('log', '-1', '--format=%s')
    Assert-True ($subj.Text -eq '收进：测试 · 你好') "提交信息是中文标题（$($subj.Text)）"
    $an = Git-At $script:workRepo @('log', '-1', '--format=%an')
    Assert-True ($an.Text -eq '洄汐') '默认署名是洄汐'
    Assert-True ($up.Text -match '署名 洄汐') '回执里写明署名'
    $ae = Git-At $script:workRepo @('log', '-1', '--format=%ae')
    Assert-True ($ae.Text -eq 'test@example.invalid') '邮箱仍是配置的 GitHub 邮箱'
    $tags = Git-At $script:workRepo @('tag', '-l')
    Assert-True ($tags.Text -match '2026-12-25-hello-v1') '打了 v1 tag'
    $ahead = Git-At $script:workRepo @('rev-parse', 'HEAD')
    $remoteHead = Git-At $script:bare @('rev-parse', 'main')
    Assert-True ($ahead.Text -eq $remoteHead.Text) '提交已推到远端'
    $remoteTags = Git-At $script:bare @('tag', '-l')
    Assert-True ($remoteTags.Text -match '2026-12-25-hello-v1') 'v1 tag 也推到了远端'
    $readme = Get-Content -Raw -LiteralPath (Join-Path $script:workRepo 'README.md') -Encoding utf8
    Assert-True ($readme -match '2026-12-25-hello') 'README 目录出现新项目'
    Assert-True ($readme -match '\| \d{4}-\d{2}-\d{2} \| \[测试 · 你好\]') 'README 目录日期是 ISO 格式'
    Assert-True ($readme -match '还空着' -eq $false) 'README 空占位行被替掉'
    $st = Git-At $script:workRepo @('status', '--porcelain')
    Assert-True ($st.Text -eq '') 'upload 后工作树干净'

    $chk = Run-Maid @('check')
    Assert-True ($chk.Code -eq 0) "check 通过：$($chk.Code)"
    if ($chk.Code -ne 0) { Write-Host $chk.Text }
    $lst = Run-Maid @('list')
    Assert-True ($lst.Text -match '测试 · 你好') 'list 列出项目'
    Assert-True ($lst.Text -match '\d{4}-\d{2}-\d{2}\s+测试 · 你好') 'list 日期是 ISO 格式'

    Write-Host "== 情景二：同一 slug 一模一样再交，被拒且不出提交 =="
    $preDupHead = (Git-At $script:workRepo @('rev-parse', 'HEAD')).Text
    $preDupCount = (Git-At $script:workRepo @('rev-list', '--count', 'HEAD')).Text
    $preDupTags = (Git-At $script:workRepo @('tag', '-l')).Text
    $dup = Run-Maid @('upload', $fx, '-Slug', '2026-12-25-hello', '-Title', '重了', '-Exclude', '03-内容采集', '-SkipRelease')
    Assert-True ($dup.Code -ne 0) '同 slug 无改动被拒'
    Assert-True ($dup.Text -match '一模一样|没有真实改动') '说清没有真实改动'
    Assert-True ((Git-At $script:workRepo @('rev-parse', 'HEAD')).Text -eq $preDupHead) '没有新提交（HEAD 不动）'
    Assert-True ((Git-At $script:workRepo @('rev-list', '--count', 'HEAD')).Text -eq $preDupCount) '提交数不变'
    Assert-True ((Git-At $script:workRepo @('tag', '-l')).Text -eq $preDupTags) '没有多出新 tag'
    $st = Git-At $script:workRepo @('status', '--porcelain')
    Assert-True ($st.Text -eq '') '被拒后工作树干净'

    Write-Host "== 情景三：文件被动过，check 会叫 =="
    $notesPath = Join-Path $pd 'notes.md'
    $origNotes = [IO.File]::ReadAllText($notesPath)
    [IO.File]::AppendAllText($notesPath, "`n偷改一行`n", [Text.UTF8Encoding]::new($false))
    $bad = Run-Maid @('check')
    Assert-True ($bad.Code -ne 0) '篡改后 check 失败'
    Assert-True ($bad.Text -match '指纹对不上' -or $bad.Text -match '大小对不上') 'check 指出哪件对不上'
    [IO.File]::WriteAllText($notesPath, $origNotes, [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $pd 'extra.txt'), "extra`n", [Text.UTF8Encoding]::new($false))
    $extra = Run-Maid @('check')
    Assert-True ($extra.Code -ne 0) '多出文件 check 失败'
    Assert-True ($extra.Text -match '没人认领') 'check 指出没人认领的文件'
    Remove-Item -LiteralPath (Join-Path $pd 'extra.txt') -Force
    $okAgain = Run-Maid @('check')
    Assert-True ($okAgain.Code -eq 0) '复原后 check 又通过'

    Write-Host "== 情景四：文本里像密钥，停下来，不打印内容 =="
    $leak = Join-Path $script:tmpRoot 'fixture-leak'
    $null = New-Item -ItemType Directory -Path $leak -Force
    $fakeToken = 'ghp_' + ('A' * 36)
    [IO.File]::WriteAllText((Join-Path $leak 'notes.md'), "第一行`n第二个东西：$fakeToken`n", [Text.UTF8Encoding]::new($false))
    $blocked = Run-Maid @('upload', $leak, '-Slug', 'leaky', '-SkipRelease')
    Assert-True ($blocked.Code -ne 0) '带密钥形态被拦'
    Assert-True ($blocked.Text -match 'GitHub token') '报出命中哪一类'
    Assert-True ($blocked.Text -match 'notes\.md:2') '报出文件和行号'
    Assert-True ($blocked.Text -notmatch 'ghp_') '没有把命中的内容打出来'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $script:workRepo 'projects/leaky'))) '被拦时没留下目录'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $script:workRepo 'maid/manifests/leaky.json'))) '被拦时没留下 manifest'
    $st = Git-At $script:workRepo @('status', '--porcelain')
    Assert-True ($st.Text -eq '') '被拦后工作树仍然干净'

    Write-Host "== 情景五：超大文件被拦 =="
    $big = Join-Path $script:tmpRoot 'fixture-big'
    $null = New-Item -ItemType Directory -Path $big -Force
    $fs = [IO.File]::Create((Join-Path $big 'huge.bin'))
    try { $fs.SetLength(52428801) } finally { $fs.Dispose() }
    $blocked2 = Run-Maid @('upload', $big, '-Slug', 'too-big', '-SkipRelease')
    Assert-True ($blocked2.Code -ne 0) '超过 50 MiB 被拦'
    Assert-True ($blocked2.Text -match '超过单文件上限') '说清是哪条上限'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $script:workRepo 'projects/too-big'))) '被拦时没留下目录'

    Write-Host "== 情景六：全被略过 = 没有可收的 =="
    $none = Join-Path $script:tmpRoot 'fixture-none'
    $null = New-Item -ItemType Directory -Path $none -Force
    [IO.File]::WriteAllText((Join-Path $none '.env'), "A=1`n", [Text.UTF8Encoding]::new($false))
    $blocked3 = Run-Maid @('upload', $none, '-Slug', 'nothing', '-SkipRelease')
    Assert-True ($blocked3.Code -ne 0) '空项目被拦'
    Assert-True ($blocked3.Text -match '没有可收的文件') '说清没有可收的'

    Write-Host "== 情景七：-WithMedia 明说才带原片 =="
    $media = Join-Path $script:tmpRoot 'fixture-media'
    $null = New-Item -ItemType Directory -Path $media -Force
    [IO.File]::WriteAllText((Join-Path $media 'clip.mp4'), "pretend video`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $media 'readme.md'), "readme`n", [Text.UTF8Encoding]::new($false))
    $wm = Run-Maid @('upload', $media, '-Slug', '2026-12-25-media', '-Title', '带原片', '-WithMedia', '-Sign', '测试署名', '-SkipRelease')
    Assert-True ($wm.Code -eq 0) "WithMedia 上传成功：$($wm.Code)"
    if ($wm.Code -ne 0) { Write-Host $wm.Text }
    Assert-True (Test-Path -LiteralPath (Join-Path $script:workRepo 'projects/2026-12-25-media/clip.mp4')) '明说后原片收进来了'
    $an2 = Git-At $script:workRepo @('log', '-1', '--format=%an')
    Assert-True ($an2.Text -eq '测试署名') "换署名后作者是测试署名（$($an2.Text)）"
    $ae2 = Git-At $script:workRepo @('log', '-1', '--format=%ae')
    Assert-True ($ae2.Text -eq 'test@example.invalid') '换署名后邮箱不变'
    Assert-True ($wm.Text -match '署名 测试署名') '回执里写明这次用的是换过的署名'
    $chk2 = Run-Maid @('check')
    Assert-True ($chk2.Code -eq 0) '两件都收下后 check 仍通过'
    $lst2 = Run-Maid @('list')
    Assert-True (($lst2.Text -match '带原片') -and ($lst2.Text -match '测试 · 你好')) 'list 显示两个项目'

    Write-Host "== 情景八：同一 slug 续收成 v2（修改 / 新增 / 删除）=="
    [IO.File]::WriteAllText((Join-Path $fx 'notes.md'), "# 你好 v2`n`n续收带一行新内容。`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $fx 'sub/new.md'), "new in v2`n", [Text.UTF8Encoding]::new($false))
    Remove-Item -LiteralPath (Join-Path $fx 'sub/data.txt') -Force
    $v2 = Run-Maid @('upload', $fx, '-Slug', '2026-12-25-hello', '-Exclude', '03-内容采集', '-SkipRelease')
    Assert-True ($v2.Code -eq 0) "续收 v2 退出码 0：$($v2.Code)"
    if ($v2.Code -ne 0) { Write-Host $v2.Text }
    Assert-True ($v2.Text -match '续收') '回执写明续收'
    Assert-True ($v2.Text -match '2026-12-25-hello-v2') '回执写明 v2 tag'
    Assert-True ($v2.Text -match '新增 1') '回执列新增 1'
    Assert-True ($v2.Text -match '修改 1') '回执列修改 1'
    Assert-True ($v2.Text -match '删除 1') '回执列删除 1'
    $mf2 = Get-Content -Raw -LiteralPath (Join-Path $script:workRepo 'maid/manifests/2026-12-25-hello.json') -Encoding utf8 | ConvertFrom-Json
    Assert-True ([int]$mf2.version -eq 2) 'manifest 版本号 2'
    Assert-True ($mf2.tag -eq '2026-12-25-hello-v2') 'manifest 记了 v2 的 tag'
    Assert-True ($mf2.kind -eq '续收') 'manifest 记了续收'
    Assert-True ($mf2.title -eq '测试 · 你好') '没传 Title 沿用上一版标题'
    Assert-True ($mf2.notes -eq '第一件') '没传 Notes 沿用上一版说明'
    Assert-True ([int]$mf2.changes.added -eq 1 -and [int]$mf2.changes.modified -eq 1 -and [int]$mf2.changes.deleted -eq 1) 'manifest 改动计数 1 / 1 / 1'
    Assert-True ((@($mf2.changes.addedPaths) -join ',') -eq 'sub/new.md') 'manifest 记了新增路径'
    Assert-True ((@($mf2.changes.modifiedPaths) -join ',') -eq 'notes.md') 'manifest 记了修改路径'
    Assert-True ((@($mf2.changes.deletedPaths) -join ',') -eq 'sub/data.txt') 'manifest 记了删除路径'
    Assert-True ([int]$mf2.totals.files -eq 2) 'v2 文件数 2'
    Assert-True (Test-Path -LiteralPath (Join-Path $pd 'sub/new.md')) '新文件进了最新快照'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $pd 'sub/data.txt'))) '源里没了的文件从最新快照移除'
    Assert-True ((Get-Content -Raw -LiteralPath (Join-Path $pd 'notes.md') -Encoding utf8) -match '你好 v2') '改过的文件被覆盖'
    $sha2 = Get-Content -Raw -LiteralPath (Join-Path $script:workRepo 'maid/manifests/2026-12-25-hello.sha256') -Encoding utf8
    Assert-True (($sha2 -match 'sub/new\.md') -and ($sha2 -notmatch 'sub/data\.txt')) '.sha256 跟着换成 v2'
    $subj2 = Git-At $script:workRepo @('log', '-1', '--format=%s')
    Assert-True ($subj2.Text -eq '续收：测试 · 你好') "续收提交标题（$($subj2.Text)）"
    $body2 = Git-At $script:workRepo @('log', '-1', '--format=%b')
    Assert-True (($body2.Text -match '新增 1') -and ($body2.Text -match '修改 1') -and ($body2.Text -match '删除 1')) '提交正文列明增改删数量'
    Assert-True ($body2.Text -match '2026-12-25-hello-v2') '提交正文写版本 tag'
    $anV2 = Git-At $script:workRepo @('log', '-1', '--format=%an')
    Assert-True ($anV2.Text -eq '洄汐') 'v2 默认署名仍是洄汐'
    $tags2 = Git-At $script:workRepo @('tag', '-l')
    Assert-True (($tags2.Text -match '2026-12-25-hello-v1') -and ($tags2.Text -match '2026-12-25-hello-v2')) 'v1 与 v2 tag 都在'
    $oldData = Git-At $script:workRepo @('show', '2026-12-25-hello-v1:projects/2026-12-25-hello/sub/data.txt')
    Assert-True ($oldData.Code -eq 0 -and $oldData.Text -eq 'data') '旧版还在 v1 的历史里'
    $remoteTags2 = Git-At $script:bare @('tag', '-l')
    Assert-True ($remoteTags2.Text -match '2026-12-25-hello-v2') 'v2 tag 也推到了远端'
    $readmeV2 = Get-Content -Raw -LiteralPath (Join-Path $script:workRepo 'README.md') -Encoding utf8
    Assert-True ($readmeV2 -match '2026-12-25-hello-v2') 'README 目录更新到 v2 tag'
    Assert-True (([regex]::Matches($readmeV2, 'projects/2026-12-25-hello/')).Count -eq 1) 'README 里同一项目仍只有一行'
    $chkV2 = Run-Maid @('check')
    Assert-True ($chkV2.Code -eq 0) '续收后 check 通过'
    $lstV2 = Run-Maid @('list')
    Assert-True ($lstV2.Text -match 'v2') 'list 显示 v2'

    Write-Host "== 情景九：续收 v3 可换 Title / Notes / Sign，也能改 Exclude / WithMedia =="
    $v3 = Run-Maid @('upload', $fx, '-Slug', '2026-12-25-hello', '-Title', '带原片版', '-Notes', 'v3 的说明', '-Sign', '续收署名', '-WithMedia', '-SkipRelease')
    Assert-True ($v3.Code -eq 0) "续收 v3 退出码 0：$($v3.Code)"
    if ($v3.Code -ne 0) { Write-Host $v3.Text }
    $mf3 = Get-Content -Raw -LiteralPath (Join-Path $script:workRepo 'maid/manifests/2026-12-25-hello.json') -Encoding utf8 | ConvertFrom-Json
    Assert-True ([int]$mf3.version -eq 3 -and $mf3.tag -eq '2026-12-25-hello-v3') 'manifest 版本号 3 + tag'
    Assert-True ($mf3.title -eq '带原片版' -and $mf3.notes -eq 'v3 的说明') '传了 Title / Notes 就用新的'
    Assert-True ([int]$mf3.changes.added -eq 2 -and [int]$mf3.changes.modified -eq 0 -and [int]$mf3.changes.deleted -eq 0) 'v3 改动：新增 2'
    Assert-True (Test-Path -LiteralPath (Join-Path $pd 'clip.mp4')) 'WithMedia 这次打开后原片收进来'
    Assert-True (Test-Path -LiteralPath (Join-Path $pd '03-内容采集/raw.md')) '这次没传 -Exclude，点名的目录收进来'
    $an3 = Git-At $script:workRepo @('log', '-1', '--format=%an')
    Assert-True ($an3.Text -eq '续收署名') '续收可换署名'
    $ae3 = Git-At $script:workRepo @('log', '-1', '--format=%ae')
    Assert-True ($ae3.Text -eq 'test@example.invalid') '续收换署名后邮箱不变'
    Assert-True ($v3.Text -match '署名 续收署名') '回执里写明这次的署名'
    $readmeV3 = Get-Content -Raw -LiteralPath (Join-Path $script:workRepo 'README.md') -Encoding utf8
    Assert-True (($readmeV3 -match 'v3') -and ($readmeV3 -match '带原片版')) 'README 目录换成新标题与 v3'
    $chkV3 = Run-Maid @('check')
    Assert-True ($chkV3.Code -eq 0) '续收到 v3 后 check 通过'

    Write-Host "== 情景十：续收中途出错要回滚，不留半成品 =="
    $readmePath = Join-Path $script:workRepo 'README.md'
    $readmeBefore = [IO.File]::ReadAllText($readmePath)
    $shaBefore = [IO.File]::ReadAllText((Join-Path $script:workRepo 'maid/manifests/2026-12-25-hello.sha256'))
    $notesV3 = [IO.File]::ReadAllText((Join-Path $pd 'notes.md'))
    $preFailHead = (Git-At $script:workRepo @('rev-parse', 'HEAD')).Text
    [IO.File]::WriteAllText($readmePath, ($readmeBefore -replace '<!-- MAID:INDEX:END -->', '<!-- MAID:INDEX:BROKEN -->'), [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $fx 'notes.md'), "# 这次会失败`n", [Text.UTF8Encoding]::new($false))
    $failUp = Run-Maid @('upload', $fx, '-Slug', '2026-12-25-hello', '-SkipRelease')
    Assert-True ($failUp.Code -ne 0) '中途出错时 upload 失败'
    Assert-True ($failUp.Text -match '已撤掉') '回执式地说清已经回滚'
    Assert-True ((Git-At $script:workRepo @('rev-parse', 'HEAD')).Text -eq $preFailHead) '失败后没有多出提交'
    Assert-True ((Get-Content -Raw -LiteralPath (Join-Path $pd 'notes.md') -Encoding utf8) -eq $notesV3) '失败后最新快照回到 v3'
    Assert-True (Test-Path -LiteralPath (Join-Path $pd 'clip.mp4') -PathType Leaf) 'v3 收进来的文件还在'
    $mfAfterFail = Get-Content -Raw -LiteralPath (Join-Path $script:workRepo 'maid/manifests/2026-12-25-hello.json') -Encoding utf8 | ConvertFrom-Json
    Assert-True ([int]$mfAfterFail.version -eq 3) '失败后 manifest 仍是 v3'
    Assert-True ([IO.File]::ReadAllText((Join-Path $script:workRepo 'maid/manifests/2026-12-25-hello.sha256')) -eq $shaBefore) '失败后 .sha256 仍是 v3'
    [IO.File]::WriteAllText($readmePath, $readmeBefore, [Text.UTF8Encoding]::new($false))
    $stAfterFail = Git-At $script:workRepo @('status', '--porcelain')
    Assert-True ($stAfterFail.Text -eq '') '把 README 还原后工作树干净'
    $chkAfterFail = Run-Maid @('check')
    Assert-True ($chkAfterFail.Code -eq 0) '回滚后 check 通过'

    Write-Host "== 情景十一：换一台 core.autocrlf=true 的机器克隆，指纹仍然对得上 =="
    $cloneDir = Join-Path $script:tmpRoot 'clone-check'
    $null = Git-At $script:tmpRoot @('clone', '-q', '--branch', 'main', '--config', 'core.autocrlf=true', $script:bare, $cloneDir)
    $cloneOut = & pwsh -NoProfile -File (Join-Path $cloneDir 'tools/maid.ps1') check 2>&1
    $cloneCode = [int]$LASTEXITCODE
    $cloneText = (@($cloneOut | ForEach-Object { [string]$_ }) -join "`n")
    Assert-True ($cloneCode -eq 0) "克隆后 check 通过：$cloneCode"
    if ($cloneCode -ne 0) { Write-Host $cloneText }
    Assert-True ($cloneText -match '2 个项目') '克隆里仍是 2 个已收项目'
}
catch {
    $script:failures++
    Write-Host "  FAIL 测试脚本异常：$($_.Exception.Message)" -ForegroundColor Red
    Write-Host $_.ScriptStackTrace
}
finally {
    $tmpFull = [System.IO.Path]::GetFullPath($script:tmpRoot)
    $tempBase = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath())
    if ($tmpFull.StartsWith($tempBase, [System.StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $tmpFull)) {
        Remove-Item -LiteralPath $tmpFull -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host ""
Write-Host "通过 $($script:passes) 项，失败 $($script:failures) 项。"
if ($script:failures -gt 0) { exit 1 }
Write-Host "女仆的规矩没问题。"
