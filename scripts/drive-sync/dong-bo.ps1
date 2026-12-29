<#
Cứ 5 phút chép file Excel công nghệ và bảng tốc độ sang thư mục Google Drive
nếu file có thay đổi.
File gốc chỉ được đọc, không sửa, không đổi tên, không di chuyển.

  Cai-dat.bat         chọn file, chọn thư mục Drive, bật tự chạy
  Cap-nhat-ngay.bat   chép ngay, không chờ tới giờ
  Go-bo.bat           tắt tự chạy
#>
param(
    [ValidateSet('Setup', 'Run', 'Once', 'Now', 'Remove')] [string]$Mode = 'Setup',
    [string]$HomeDir = (Join-Path $env:LOCALAPPDATA 'YidoanDriveSync'),
    [int]$EverySeconds = 300,
    # Lúc mới bật máy Drive chưa sẵn sàng, hoặc file đang lưu dở: thử lại sớm.
    [int]$RetrySeconds = 60
)
$ErrorActionPreference = 'Stop'
$ConfigFile = Join-Path $HomeDir 'cau-hinh.json'
$LogFile = Join-Path $HomeDir 'nhat-ky.txt'
$Shortcut = Join-Path ([Environment]::GetFolderPath('Startup')) 'Yidoan - dong bo cong nghe.lnk'
$Kinds = @(
    [pscustomobject]@{ Key = 'Tech'; Name = 'công nghệ'; Target = 'cong-nghe-YIDOAN.xlsx'; Tab = 'Công nghệ' }
    [pscustomobject]@{ Key = 'Speed'; Name = 'tốc độ'; Target = 'toc-do-YIDOAN.xlsx'; Tab = 'Tốc độ' }
)
$LastLog = @{}

function Write-SyncLog([string]$Name, [string]$Text) {
    # Chỉ ghi khi có chuyện mới, và giữ file nhật ký nhỏ.
    if ($LastLog[$Name] -eq $Text) { return }
    $LastLog[$Name] = $Text
    $lines = @()
    if (Test-Path -LiteralPath $LogFile) {
        $lines = @(Get-Content -LiteralPath $LogFile -Encoding UTF8 | Select-Object -Last 200)
    }
    $lines += ('{0:dd/MM/yyyy HH:mm:ss}  {1}' -f (Get-Date), "File ${Name}: $Text")
    [IO.File]::WriteAllLines($LogFile, [string[]]$lines, (New-Object Text.UTF8Encoding $true))
}

function Read-SharedFile([string]$Path) {
    # Cho phép Excel vẫn đang mở và lưu file này.
    $share = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
    $in = New-Object IO.FileStream($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, $share)
    try {
        $out = New-Object IO.MemoryStream
        $in.CopyTo($out)
        return , $out.ToArray()
    } finally { $in.Dispose() }
}

function Test-Xlsx([byte[]]$Bytes) {
    # Đọc được mục lục zip nghĩa là file đã lưu xong, không bị cụt.
    Add-Type -AssemblyName System.IO.Compression
    try {
        $zip = New-Object IO.Compression.ZipArchive((New-Object IO.MemoryStream(, $Bytes)))
        try { return $null -ne $zip.GetEntry('xl/workbook.xml') } finally { $zip.Dispose() }
    } catch { return $false }
}

function Test-TechFile([byte[]]$Bytes) {
    # File công nghệ có tiêu đề 品种 cùng NSL hoặc 通道设定, giống cách app nhận ra.
    $zip = New-Object IO.Compression.ZipArchive((New-Object IO.MemoryStream(, $Bytes)))
    try {
        $entry = $zip.GetEntry('xl/sharedStrings.xml')
        if (-not $entry) { return $false }
        $reader = New-Object IO.StreamReader($entry.Open(), [Text.Encoding]::UTF8)
        try { $text = $reader.ReadToEnd() } finally { $reader.Dispose() }
        return $text.Contains('>品种<') -and ($text.Contains('>NSL<') -or $text.Contains('>通道设定<'))
    } finally { $zip.Dispose() }
}

function Get-Hash([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($Bytes)) } finally { $sha.Dispose() }
}

function Test-DriveFull([string]$Folder) {
    # Drive hết chỗ thì file vẫn chép được vào ổ G: nhưng không lên mạng.
    try { return (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Folder))).AvailableFreeSpace -lt 5MB }
    catch { return $false }
}

function Sync-File([string]$Name, [string]$Source, [string]$Folder, [string]$TargetName) {
    # Trả về: Copied, Same, Full hoặc Failed
    try {
        if (-not (Test-Path -LiteralPath $Source)) {
            Write-SyncLog $Name "không thấy file gốc: $Source. Nếu file đã đổi tên hoặc chuyển chỗ, hãy chạy lại Cai-dat.bat."
            return 'Failed'
        }
        if (-not (Test-Path -LiteralPath $Folder)) {
            Write-SyncLog $Name "không thấy thư mục Google Drive: $Folder"
            return 'Failed'
        }
        $bytes = Read-SharedFile $Source
        if (-not (Test-Xlsx $bytes)) {
            Write-SyncLog $Name 'đang lưu dở hoặc không phải .xlsx, chờ lần sau.'
            return 'Failed'
        }
        $target = Join-Path $Folder $TargetName
        if ((Test-Path -LiteralPath $target) -and
            (Get-Hash (Read-SharedFile $target)) -eq (Get-Hash $bytes)) {
            if (-not (Test-DriveFull $Folder)) { return 'Same' }
            Write-SyncLog $Name 'Google Drive hết dung lượng: bản mới chưa lên mạng được.'
            return 'Full'
        }
        # Ghi vào chính file cũ để Google Drive giữ nguyên link chia sẻ.
        $out = New-Object IO.FileStream($target, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::Write, [IO.FileShare]::Read)
        try {
            $out.Write($bytes, 0, $bytes.Length)
            $out.SetLength($bytes.Length)
        } finally { $out.Dispose() }
        $LastLog.Remove($Name)
        Write-SyncLog $Name "đã chép bản mới ($([math]::Round($bytes.Length / 1KB)) KB)."
        if (Test-DriveFull $Folder) {
            Write-SyncLog $Name 'Google Drive hết dung lượng: bản mới chưa lên mạng được.'
            return 'Full'
        }
        return 'Copied'
    } catch {
        Write-SyncLog $Name "chưa chép được: $($_.Exception.Message)"
        return 'Failed'
    }
}

function Get-NameKey([string]$Path) {
    # Bỏ dấu tiếng Việt, khoảng trắng và dấu câu để so tên file.
    $text = [IO.Path]::GetFileNameWithoutExtension($Path).ToLowerInvariant().Replace([char]0x111, 'd')
    $text = $text.Normalize([Text.NormalizationForm]::FormD) -replace '\p{M}', ''
    return $text.Normalize([Text.NormalizationForm]::FormC) -replace '[^\p{L}\p{N}]', ''
}

function Find-Renamed($Kind, [string]$Source, [string]$Folder) {
    # File gốc biến mất thì tìm trong cùng thư mục: đúng nội dung vừa chép lần
    # trước, hoặc tên chỉ khác dấu. Có nhiều file giống nhau thì không đoán.
    Start-Sleep -Seconds 3 # Excel đang lưu có thể làm file vắng mặt một lát.
    if (Test-Path -LiteralPath $Source) { return $Source }
    $parent = Split-Path -Parent $Source
    if (-not (Test-Path -LiteralPath $parent)) { return $null }
    $files = @(Get-ChildItem -LiteralPath $parent -File | Where-Object { $_.Extension -eq '.xlsx' -and $_.Name -notlike '~$*' })
    $sameName = @($files | Where-Object { (Get-NameKey $_.Name) -eq (Get-NameKey $Source) })

    $same = @()
    $target = Join-Path $Folder $Kind.Target
    if (Test-Path -LiteralPath $target) {
        $last = Read-SharedFile $target
        $hash = Get-Hash $last
        $same = @($files | Where-Object { $_.Length -eq $last.Length -and (Get-Hash (Read-SharedFile $_.FullName)) -eq $hash })
    }
    foreach ($found in $same, $sameName) {
        if ($found.Count -ne 1) { continue }
        $bytes = Read-SharedFile $found[0].FullName
        if ((Test-Xlsx $bytes) -and (Test-TechFile $bytes) -eq ($Kind.Key -eq 'Tech')) { return $found[0].FullName }
    }
    return $null
}

function Save-Config($Config) {
    [IO.File]::WriteAllText($ConfigFile, ($Config | ConvertTo-Json), (New-Object Text.UTF8Encoding $true))
}

function Sync-All($Config) {
    foreach ($kind in $Kinds) {
        $source = $Config.($kind.Key)
        if (-not $source) { continue }
        if (-not (Test-Path -LiteralPath $source)) {
            $found = try { Find-Renamed $kind $source $Config.Folder } catch { $null }
            if ($found -and $found -ne $source) {
                Write-SyncLog $kind.Name "đã đổi tên thành $(Split-Path -Leaf $found), tiếp tục theo file này."
                $source = $found
                $Config.($kind.Key) = $found
                Save-Config $Config
            }
        }
        [pscustomobject]@{
            Kind   = $kind
            Source = $source
            Status = Sync-File $kind.Name $source $Config.Folder $kind.Target
        }
    }
}

function Read-Config {
    if (-not (Test-Path -LiteralPath $ConfigFile)) { return $null }
    $saved = Get-Content -LiteralPath $ConfigFile -Raw -Encoding UTF8 | ConvertFrom-Json
    # Bản đầu chỉ có một file công nghệ, ghi ở ô Source.
    $tech = if ($saved.Tech) { $saved.Tech } else { $saved.Source }
    return [pscustomobject]@{ Tech = $tech; Speed = $saved.Speed; Folder = $saved.Folder }
}

function Stop-Running {
    # Chỉ dừng đúng tiến trình mà chương trình này đã ghi lại.
    $pidFile = Join-Path $HomeDir 'dang-chay.txt'
    if (-not (Test-Path -LiteralPath $pidFile)) { return }
    $id = [int](Get-Content -LiteralPath $pidFile -TotalCount 1)
    $process = Get-CimInstance Win32_Process -Filter "ProcessId=$id" -ErrorAction SilentlyContinue
    if ($process -and $process.CommandLine -like '*dong-bo.ps1*-Mode Run*') {
        Stop-Process -Id $id -Force -Confirm:$false
    }
    Remove-Item -LiteralPath $pidFile -Force
}

function Select-Excel([string]$Name, [string]$Step, [string]$Current) {
    # Trả về đường dẫn; bấm Hủy thì giữ file đang dùng, chưa có thì bỏ qua file này.
    while ($true) {
        $pick = New-Object Windows.Forms.OpenFileDialog
        $pick.Title = "${Step}: chọn file Excel $Name" +
            $(if ($Current) { ' (bấm Hủy để giữ file đang dùng)' } else { ' (bấm Hủy nếu không dùng)' })
        $pick.Filter = 'Excel (*.xlsx)|*.xlsx'
        if ($Current -and (Test-Path -LiteralPath $Current)) {
            $pick.InitialDirectory = Split-Path -Parent $Current
            $pick.FileName = Split-Path -Leaf $Current
        }
        if ($pick.ShowDialog() -ne 'OK') { return $Current }
        $bytes = Read-SharedFile $pick.FileName
        if (-not (Test-Xlsx $bytes)) {
            Show-Message 'File này không mở được. Hãy chọn file Excel .xlsx.' 'Warning'
        } elseif ((Test-TechFile $bytes) -ne ($Name -eq 'công nghệ')) {
            Show-Message "Có vẻ đây không phải file $Name. Hãy chọn lại." 'Warning'
        } else {
            return $pick.FileName
        }
    }
}

function Show-Message([string]$Text, [string]$Icon = 'Information') {
    [void][Windows.Forms.MessageBox]::Show($Text, 'YIDOAN - đồng bộ Excel', 'OK', $Icon)
}

switch ($Mode) {
    'Once' { Sync-All (Read-Config) | ForEach-Object { "$($_.Kind.Key) $($_.Status)" } }

    'Now' {
        Add-Type -AssemblyName System.Windows.Forms
        $config = Read-Config
        if (-not $config) {
            Show-Message 'Chưa cài. Hãy chạy Cai-dat.bat trước.' 'Warning'
            return
        }
        $icon = 'Information'
        $lines = foreach ($item in Sync-All $config) {
            $saved = if (Test-Path -LiteralPath $item.Source) {
                ' (file gốc lưu lúc {0:HH:mm dd/MM})' -f (Get-Item -LiteralPath $item.Source).LastWriteTime
            }
            if ($item.Status -in 'Full', 'Failed') { $icon = 'Warning' }
            $text = switch ($item.Status) {
                'Copied' { 'đã chép bản mới' }
                'Same' { 'Google Drive đã có bản mới nhất' }
                default { $LastLog[$item.Kind.Name] }
            }
            "File $($item.Kind.Name): $text$saved"
        }
        Show-Message (($lines -join "`n`n") + "`n`nVừa sửa mà chưa thấy thì hãy bấm Lưu trong Excel rồi chạy lại.") $icon
    }

    'Run' {
        $PID | Set-Content -LiteralPath (Join-Path $HomeDir 'dang-chay.txt') -Encoding ASCII
        while ($true) {
            $wait = $EverySeconds
            try {
                $config = Read-Config
                if ($config -and (Sync-All $config | Where-Object Status -eq 'Failed')) { $wait = $RetrySeconds }
            } catch { $wait = $RetrySeconds }
            Start-Sleep -Seconds $wait
        }
    }

    'Remove' {
        Add-Type -AssemblyName System.Windows.Forms
        Stop-Running
        if (Test-Path -LiteralPath $Shortcut) { Remove-Item -LiteralPath $Shortcut -Force }
        Show-Message 'Đã tắt tự đồng bộ. File Excel gốc và bản trên Google Drive vẫn còn nguyên.'
    }

    'Setup' {
        Add-Type -AssemblyName System.Windows.Forms
        $old = Read-Config
        $tech = Select-Excel 'công nghệ' 'Bước 1/3' $old.Tech
        $speed = Select-Excel 'tốc độ' 'Bước 2/3' $old.Speed
        if (-not $tech -and -not $speed) { return }
        $folder = New-Object Windows.Forms.FolderBrowserDialog
        $folder.Description = 'Bước 3/3: chọn một thư mục nằm trong Google Drive (ví dụ G:\My Drive)'
        if ($old.Folder) { $folder.SelectedPath = $old.Folder }
        if ($folder.ShowDialog() -ne 'OK') { return }
        foreach ($source in $tech, $speed) {
            if ($source -and (Split-Path -Parent $source).TrimEnd('\') -eq $folder.SelectedPath.TrimEnd('\')) {
                Show-Message 'Thư mục Google Drive phải khác thư mục chứa file gốc.' 'Warning'
                return
            }
        }

        # Chọn nhầm gốc ổ Drive thì vào thư mục My Drive bên trong, gốc ổ không ghi được.
        $target = $folder.SelectedPath
        if ($target -eq [IO.Path]::GetPathRoot($target)) {
            $inner = 'My Drive', 'Drive của tôi' | ForEach-Object { Join-Path $target $_ } |
                Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
            if ($inner) { $target = $inner }
        }

        [void](New-Item -ItemType Directory -Force -Path $HomeDir)
        $script = Join-Path $HomeDir 'dong-bo.ps1'
        if ($PSCommandPath -ne $script) { Copy-Item -LiteralPath $PSCommandPath -Destination $script -Force }
        $config = [pscustomobject]@{ Tech = $tech; Speed = $speed; Folder = $target }
        Save-Config $config

        $failed = @(Sync-All $config | Where-Object Status -eq 'Failed' |
            ForEach-Object { "File $($_.Kind.Name): $($LastLog[$_.Kind.Name])" })
        if ($failed) {
            Show-Message ("Chưa bật được.`n" + ($failed -join "`n")) 'Warning'
            return
        }
        if (Test-DriveFull $target) {
            Show-Message 'Google Drive đã hết dung lượng. Vẫn bật tự chạy, nhưng phải xóa bớt trên Drive thì bản mới mới lên mạng được.' 'Warning'
        }

        Stop-Running
        $arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`" -Mode Run"
        $link = (New-Object -ComObject WScript.Shell).CreateShortcut($Shortcut)
        $link.TargetPath = Join-Path $PSHOME 'powershell.exe'
        $link.Arguments = $arguments
        $link.WindowStyle = 7
        $link.Save()
        Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -ArgumentList $arguments -WindowStyle Hidden

        Show-Message ("Xong. Từ giờ cứ lưu Excel như bình thường, chậm nhất 5 phút sau Google Drive có bản mới.`n`n" +
            "Việc còn lại, làm một lần cho mỗi file:`n1. Mở Google Drive, tìm file:`n" +
            (($Kinds | Where-Object { $config.($_.Key) } | ForEach-Object { "   $($_.Target)  ->  dán link ở tab $($_.Tab)" }) -join "`n") +
            "`n2. Bấm Chia sẻ, chọn 'Bất kỳ ai có đường liên kết', rồi Sao chép đường liên kết`n" +
            '3. Trong app, vào đúng tab, bấm nút đám mây, dán link')
    }
}
