# Batch 3a acceptance probe (settings page + network page) — programmatic UIA evidence
# (screenshots unavailable in locked sessions; verify via UIA tree + shell-fatal.log probes,
#  same channel as batch2 verify-shell.ps1).
# Usage: powershell -File tools\verify-pages3a.ps1 -ExePath <path-to-ClashBarX.Avalonia.exe>
# Items: 1 six tabs + settings page controls  2 network page controls  3 language hot-swap (UIA text)
#  4 theme hot-swap (log probe)  5 silent-startup toggle persists  6 service-checks add/remove round-trip
# NOTE: runs against the real %APPDATA%\ClashBarX — settings.json is backed up and restored in finally.
param(
    [Parameter(Mandatory = $true)][string]$ExePath
)

$ErrorActionPreference = 'Continue'
$logPath = Join-Path $env:LOCALAPPDATA 'ClashBarX\logs\shell-fatal.log'
$settingsPath = Join-Path $env:APPDATA 'ClashBarX\settings.json'
$settingsBackup = Join-Path $env:TEMP ('cbx-3a-backup-' + [guid]::NewGuid().ToString('N') + '.json')
$settingsExisted = Test-Path $settingsPath
if ($settingsExisted) { Copy-Item $settingsPath $settingsBackup -Force }

$results = @()
$app = $null

function Wait-Log([string]$pattern, [int]$timeoutMs = 15000) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalMilliseconds -lt $timeoutMs) {
        if ((Test-Path $logPath) -and (Select-String -Path $logPath -Pattern ([regex]::Escape($pattern)) -Quiet)) {
            return $true
        }
        Start-Sleep -Milliseconds 100
    }
    return $false
}

function Find-ByName($root, [string]$name, [int]$timeoutMs = 5000) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalMilliseconds -lt $timeoutMs) {
        $el = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
            (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $name)))
        if ($el) { return $el }
        Start-Sleep -Milliseconds 100
    }
    return $null
}

function Click-Element($el) {
    # Avalonia TabItem UIA 只支持 ScrollItem（无 SelectionItem/Invoke——批2 MenuItemPeer 不实现
    # Invoke 的同类缺口），切页/选下拉项走 ClickablePoint + Win32 坐标点击；取点失败沿父链回退
    $cp = $null
    $target = $el
    while ($target -and (-not $cp)) {
        try { $cp = $target.GetClickablePoint() } catch { $cp = $null }
        if (-not $cp) {
            $target = [System.Windows.Automation.TreeWalker]::ControlViewWalker.GetParent($target)
        }
    }
    if (-not $cp) { Write-Output 'click: no clickable point anywhere'; return }
    $null = [Win32Click]::SetCursorPos([int]$cp.X, [int]$cp.Y)
    Start-Sleep -Milliseconds 60
    [Win32Click]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    [Win32Click]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 450
}

function Select-Tab($root, [string]$header) {
    $tab = Find-ByName $root $header
    if ($tab) {
        Click-Element $tab
        return $true
    }
    return $false
}

function Select-ComboItem($root, $combo, [string]$itemLabel) {
    # 展开走 ExpandCollapsePattern（ComboBoxPeer 支持）；项选择走坐标点击（下拉项无 SelectionItem）
    $exp = $combo.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern) -as [System.Windows.Automation.ExpandCollapsePattern]
    $exp.Expand()
    Start-Sleep -Milliseconds 400
    $item = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
        (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $itemLabel)))
    if ($item) {
        Click-Element $item
        Start-Sleep -Milliseconds 200
        return $true
    }
    return $false
}

try {
    Remove-Item $logPath -ErrorAction SilentlyContinue
    Add-Type -AssemblyName UIAutomationClient
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Win32Click {
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
}
"@

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $app = Start-Process -FilePath $ExePath -PassThru
    $handle = [IntPtr]::Zero
    while ($sw.Elapsed.TotalSeconds -lt 30) {
        $app.Refresh()
        if ($app.MainWindowHandle -ne 0) { $handle = $app.MainWindowHandle; break }
        Start-Sleep -Milliseconds 10
    }
    if ($handle -eq [IntPtr]::Zero) { throw 'main window not found' }
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($handle)
    Start-Sleep -Milliseconds 3000

    # --- 1. six tabs + settings page control inventory ---
    # Avalonia TabItem 的 UIA Name 是内容控件类型名（如 Avalonia.Controls.StackPanel）而非页签
    # 文字——文字在 TabItem 的子 Text 上（坑归档）；故按 TabItem 枚举 + 子 Text 名匹配计数
    $tabHeaders = @([char]0x4EE3 + [char]0x7406, [char]0x89C4 + [char]0x5219, [char]0x8FDE + [char]0x63A5,
        [char]0x65E5 + [char]0x5FD7, [char]0x7F51 + [char]0x7EDC, [char]0x8BBE + [char]0x7F6E)
    # 递归收集 TabItem 头文字（BFS 队列版实测取不到 AutomationElement.Current——PS 对 Queue
    # 出箱 object 的成员解析坑；递归强类型实参稳定可取，树转储同款遍历）
    $script:headerTexts = @()
    $script:tabWalker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
    function Collect-TabHeaders($el) {
        if ($el.Current.ControlType -eq [System.Windows.Automation.AutomationElement]::TabItem) {
            $child = $script:tabWalker.GetFirstChild($el)
            while ($child) {
                if ($child.Current.ControlType -eq [System.Windows.Automation.AutomationElement]::Text) {
                    $script:headerTexts += $child.Current.Name
                }
                $child = $script:tabWalker.GetNextSibling($child)
            }
            return
        }
        $child = $script:tabWalker.GetFirstChild($el)
        while ($child) { Collect-TabHeaders $child; $child = $script:tabWalker.GetNextSibling($child) }
    }
    Collect-TabHeaders $root
    $headerTexts = $script:headerTexts
    $tabsFound = @($tabHeaders | Where-Object { $headerTexts -contains $_ }).Count

    $settingsOk = Select-Tab $root ([char]0x8BBE + [char]0x7F6E)
    $appearanceCombo = Find-ByName $root ([char]0x5916 + [char]0x89C2)
    $languageCombo = Find-ByName $root ([char]0x8BED + [char]0x8A00)
    $silentBox = Find-ByName $root ([char]0x9759 + [char]0x9ED8 + [char]0x542F + [char]0x52A8)
    $autoProxyBox = Find-ByName $root ([char]0x542F + [char]0x52A8 + [char]0x65F6 + [char]0x81EA + [char]0x52A8 + [char]0x5F00 + [char]0x542F + [char]0x7CFB + [char]0x7EDF + [char]0x4EE3 + [char]0x7406)
    $checkUpdateBtn = Find-ByName $root ([char]0x68C0 + [char]0x67E5 + [char]0x66F4 + [char]0x65B0)
    $openCoreDirBtn = Find-ByName $root ([char]0x6253 + [char]0x5F00 + [char]0x5185 + [char]0x6838 + [char]0x76EE + [char]0x5F55)
    $allowLanBox = Find-ByName $root 'IPv6'
    $corpProxyBox = Find-ByName $root ([char]0x542F + [char]0x7528 + [char]0x524D + [char]0x7F6E + [char]0x4EE3 + [char]0x7406)
    $corpHostLabel = Find-ByName $root ([char]0x670D + [char]0x52A1 + [char]0x5668)
    $ssidBindBtn = Find-ByName $root ([char]0x7ED1 + [char]0x5B9A + [char]0x5F53 + [char]0x524D)
    $settingsHits = @($appearanceCombo, $languageCombo, $silentBox, $autoProxyBox, $checkUpdateBtn,
        $openCoreDirBtn, $allowLanBox, $corpProxyBox, $corpHostLabel, $ssidBindBtn) | Where-Object { $_ }
    $settingsCount = $settingsHits.Count
    $results += [pscustomobject]@{
        Item = '1 six tabs + settings page inventory'; Pass = (($tabsFound -eq 6) -and $settingsOk -and ($settingsCount -ge 10))
        Detail = "tabs=${tabsFound}/6 settings-tab-select=$settingsOk settings-controls=${settingsCount}/10"
    }

    # --- 2. network page control inventory ---
    $networkOk = Select-Tab $root ([char]0x7F51 + [char]0x7EDC)
    $bypassAddBtn = Find-ByName $root ([char]0x65B0 + [char]0x589E)
    $bypassResetBtn = Find-ByName $root ([char]0x6062 + [char]0x590D + [char]0x9ED8 + [char]0x8BA4)
    $bypassSaveBtn = Find-ByName $root ([char]0x4FDD + [char]0x5B58)
    $mixedPortLabel = Find-ByName $root ([char]0x6DF7 + [char]0x5408 + [char]0x7AEF + [char]0x53E3)
    $tproxyLabel = Find-ByName $root 'TProxy'
    $guardBox = Find-ByName $root ([char]0x81EA + [char]0x52A8 + [char]0x4EE3 + [char]0x7406 + [char]0x5B88 + [char]0x62A4)
    $guardCheckNowBtn = Find-ByName $root ([char]0x7ACB + [char]0x5373 + [char]0x68C0 + [char]0x67E5)
    $importBtn = Find-ByName $root ([char]0x5BFC + [char]0x5165)
    $importLocalBtn = Find-ByName $root ([char]0x5BFC + [char]0x5165 + [char]0x672C + [char]0x5730 + [char]0x6587 + [char]0x4EF6)
    $enableConfigBtn = Find-ByName $root ([char]0x542F + [char]0x7528)
    $removeConfigBtn = Find-ByName $root ([char]0x5220 + [char]0x9664)
    $networkHits = @($bypassAddBtn, $bypassResetBtn, $bypassSaveBtn, $mixedPortLabel, $tproxyLabel,
        $guardBox, $guardCheckNowBtn, $importBtn, $importLocalBtn, $enableConfigBtn, $removeConfigBtn) | Where-Object { $_ }
    $networkCount = $networkHits.Count
    $results += [pscustomobject]@{
        Item = '2 network page inventory'; Pass = ($networkOk -and ($networkCount -ge 11))
        Detail = "network-tab-select=$networkOk network-controls=${networkCount}/11"
    }

    # --- 3. language hot-swap: select English in settings, tab header flips to English text ---
    Select-Tab $root ([char]0x8BBE + [char]0x7F6E)
    $languageCombo = Find-ByName $root ([char]0x8BED + [char]0x8A00)
    $langSwitched = $false
    $tabEn = $false
    $tabZh = $false
    if ($languageCombo) {
        $langSwitched = Select-ComboItem $root $languageCombo 'English'
        Start-Sleep -Milliseconds 800
        $tabEn = [bool](Find-ByName $root 'Settings' 2000)
        $languageCombo = Find-ByName $root 'Language' 2000
        $null = Select-ComboItem $root $languageCombo ([char]0x4E2D + [char]0x6587)
        Start-Sleep -Milliseconds 800
        $tabZh = [bool](Find-ByName $root ([char]0x8BBE + [char]0x7F6E) 2000)
    }
    $langLog = Wait-Log 'language-applied' 5000
    $results += [pscustomobject]@{
        Item = '3 language hot-swap (UIA text flip)'; Pass = ($langSwitched -and $tabEn -and $tabZh -and $langLog)
        Detail = "combo-select=$langSwitched header-en=$tabEn header-zh-restored=$tabZh probe-log=$langLog"
    }

    # --- 4. theme hot-swap: appearance combo -> light -> dark (log probe channel) ---
    Select-Tab $root ([char]0x8BBE + [char]0x7F6E)
    $appearanceCombo = Find-ByName $root ([char]0x5916 + [char]0x89C2)
    $themeLight = $false
    $themeDark = $false
    if ($appearanceCombo) {
        $themeLight = Select-ComboItem $root $appearanceCombo ([char]0x6D45 + [char]0x8272)
        $themeDark = Select-ComboItem $root $appearanceCombo ([char]0x6DF1 + [char]0x8272)
    }
    $lightLog = Wait-Log 'theme-applied mode=Light variant=Light' 5000
    $darkLog = Wait-Log 'theme-applied mode=Dark variant=Dark' 5000
    $results += [pscustomobject]@{
        Item = '4 theme hot-swap (probe log)'; Pass = ($themeLight -and $themeDark -and $lightLog -and $darkLog)
        Detail = "combo-light=$themeLight combo-dark=$themeDark light-log=$lightLog dark-log=$darkLog"
    }

    # --- 5. silent-startup toggle persists to settings.json ---
    Select-Tab $root ([char]0x8BBE + [char]0x7F6E)
    $silentBox = Find-ByName $root ([char]0x9759 + [char]0x9ED9 + [char]0x542F + [char]0x52A8)
    $togglePersisted = $false
    $silentDetail = 'box not found'
    if ($silentBox) {
        $tog = $silentBox.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern) -as [System.Windows.Automation.TogglePattern]
        $before = $tog.Current.ToggleState.ToString()
        $tog.Toggle()
        Start-Sleep -Milliseconds 600
        $after = $tog.Current.ToggleState.ToString()
        $json = Get-Content $settingsPath -Raw -ErrorAction SilentlyContinue
        $onDisk = if ($json) { if ($after -eq 'On') { $json -match '"SilentStartupEnabled":\s*true' } else { $json -match '"SilentStartupEnabled":\s*false' } } else { $false }
        $togglePersisted = (($before -ne $after) -and $onDisk)
        $silentDetail = "state ${before}->${after} json-match=$onDisk"
        $tog.Toggle()   # restore on-screen state; file is restored from backup anyway
    }
    $results += [pscustomobject]@{
        Item = '5 silent-startup persists'; Pass = $togglePersisted
        Detail = $silentDetail
    }

    # --- 6. service-checks add/remove round-trip (v1.3.0 block) ---
    Select-Tab $root ([char]0x7F51 + [char]0x7EDC)
    $addBtn = Find-ByName $root ([char]0x6DFB + [char]0x52A0)
    $roundTrip = $false
    $roundDetail = 'add button not found'
    if ($addBtn) {
        $invoke = $addBtn.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern) -as [System.Windows.Automation.InvokePattern]
        $invoke.Invoke()
        Start-Sleep -Milliseconds 500
        # form: the two watermark TextBoxes are the only unnamed-edit pairs; find by control type on network page subtree
        $edits = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants,
            (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.AutomationElement]::Edit)))
        $draftEdits = @()
        if ($edits.Count -ge 3) {
            # name/url draft boxes are the last two edits (form appended at section bottom)
            $draftEdits = @($edits[$edits.Count - 2], $edits[$edits.Count - 1])
        }
        if ($draftEdits.Count -eq 2) {
            $probeName = 'cbx3a-probe'
            $probeUrl = 'https://cbx3a.invalid'
            $null = $draftEdits[0].GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern) -as [System.Windows.Automation.ValuePattern]
            $v0 = $draftEdits[0].GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern) -as [System.Windows.Automation.ValuePattern]
            $v0.SetValue($probeName)
            $v1 = $draftEdits[1].GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern) -as [System.Windows.Automation.ValuePattern]
            $v1.SetValue($probeUrl)
            # confirm button is the unnamed Button near the form; find by invoking last unnamed button? use localized-free approach:
            # confirm = last button in subtree whose name is empty or the section's confirm label
            $buttons = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants,
                (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.AutomationElement]::Button)))
            $confirmBtn = $null
            foreach ($b in $buttons) {
                if (-not $b.Current.Name) { $confirmBtn = $b }   # section VM localizes AddLabel/ConfirmTitle; empty-name heuristics
            }
            # fallback: confirm button shows localized text from VM — find by known zh label or en label
            if (-not $confirmBtn) {
                $confirmBtn = Find-ByName $root ([char]0x786E + [char]0x8BA4)
            }
            if (-not $confirmBtn) {
                $confirmBtn = Find-ByName $root 'Confirm'
            }
            if ($confirmBtn) {
                $ci = $confirmBtn.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern) -as [System.Windows.Automation.InvokePattern]
                $ci.Invoke()
                Start-Sleep -Milliseconds 700
                $row = Find-ByName $root $probeName 3000
                $added = [bool]$row
                if ($added) {
                    # row remove: context menu not UIA-invocable (Avalonia MenuItemPeer); use the row's ✕ button —
                    # it is an unnamed button adjacent to the row. Find button whose previous sibling name matches.
                    $del = $null
                    $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
                    $sib = $walker.GetPreviousSiblingElement($row)
                    while ($sib) {
                        if ($sib.Current.ControlType -eq [System.Windows.Automation.AutomationElement]::Button) { $del = $sib; break }
                        $sib = $walker.GetPreviousSiblingElement($sib)
                    }
                    if ($del) {
                        $di = $del.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern) -as [System.Windows.Automation.InvokePattern]
                        $di.Invoke()
                        Start-Sleep -Milliseconds 700
                        $removed = -not (Find-ByName $root $probeName 2000)
                        $roundTrip = ($added -and $removed)
                        $roundDetail = "form-fill+confirm ok added=$added removed=$removed"
                    } else {
                        $roundDetail = "added=$added but remove button not found"
                    }
                } else {
                    $roundDetail = 'row not found after confirm'
                }
            } else {
                $roundDetail = 'confirm button not found'
            }
        } else {
            $roundDetail = "draft edits found: $($draftEdits.Count)"
        }
    }
    $results += [pscustomobject]@{
        Item = '6 service-checks add/remove'; Pass = $roundTrip
        Detail = $roundDetail
    }
}
finally {
    if ($app -and -not $app.HasExited) {
        Stop-Process -Id $app.Id -Force -ErrorAction SilentlyContinue
    }
    Start-Sleep -Milliseconds 500
    if ($settingsExisted) {
        Copy-Item $settingsBackup $settingsPath -Force
        Remove-Item $settingsBackup -Force -ErrorAction SilentlyContinue
    } else {
        Remove-Item $settingsPath -Force -ErrorAction SilentlyContinue
    }
}

$results | ForEach-Object {
    $mark = if ($_.Pass) { 'PASS' } else { 'FAIL' }
    Write-Output ("[{0}] {1} -- {2}" -f $mark, $_.Item, $_.Detail)
}
$failed = @($results | Where-Object { -not $_.Pass }).Count
if ($failed -gt 0) { exit 1 } else { exit 0 }
