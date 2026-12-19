# Time Crisis 4 Recomp — самостоятельная установка с нуля на Windows

Руководство по установке Time Crisis 4 Recomp 0.2.18 с нуля для аркадной версии World (System 256).

## Задание для ИИ-ассистента

Выполни этапы 1–5. Самостоятельно скачай файлы, проверь их, запусти установщик и дождись окончания сборки. Сохрани существующие файлы пользователя. Если установка уже есть, сначала проверь её. Сообщи итоговый путь к лаунчеру и какие проверки прошли. Проверку запуска игры укажи отдельно.

## 1. Интерактивный выбор папок

Сначала проверь диски и папки в режиме чтения. До ответа пользователя не создавай папки, не скачивай файлы и не запускай установщик.

Нужны Windows x64, поддержка Direct3D 11, около 2 ГиБ под загрузки и минимум 5 ГБ под установку. Если обе папки на одном диске, учитывай суммарное место. Python и компилятор входят в установщик.

### Найди подходящие места

Выполни в PowerShell. Блок показывает локальные диски, свободное место и существующие папки верхнего уровня. При недоступности CIM используй Get-PSDrive -PSProvider FileSystem и проверь, какие диски локальные.

~~~powershell
$drives = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop
foreach ($d in $drives) {
  $basePath = $d.DeviceID + '\'
  $folders = Get-ChildItem -LiteralPath $basePath -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match 'games|gaming|игр|steam|gog|projects|проект|downloads|загруз' }
  [pscustomobject]@{
    Disk = $basePath
    FreeGiB = [math]::Round($d.FreeSpace / 1GB, 1)
    Folders = $folders.FullName -join ', '
  }
}
foreach ($parent in $HOME, $env:LOCALAPPDATA) {
  Get-ChildItem -LiteralPath $parent -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match 'games|gaming|игр|projects|проект|downloads|загруз' } |
    Select-Object -ExpandProperty FullName
}
~~~

1. Проверь найденные игровые папки и их ближайшие подпапки. Для игры предпочти существующую библиотеку Games или «Игры» с достаточным местом. Для материалов подойдут Projects или фактическая папка загрузок пользователя. Если подходящих папок нет, предложи создать Games\Time Crisis 4 внутри LocalAppData и Time Crisis 4 Setup в профиле пользователя. Разверни переменные в полные пути.
2. Для каждой пары проверь доступность родительских папок и свободное место. Отметь, какие каталоги предстоит создать. Папки игры и материалов должны быть отдельными, без вложения друг в друга. Если найден Play Time Crisis 4.exe, сообщи об этом и предложи проверить существующую установку. Занятую папку не очищай.
3. **Спроси в чате «Куда установить Time Crisis 4 и сохранить установочные файлы?»** Покажи до трёх подходящих пронумерованных вариантов. Для каждого укажи полный путь игры, полный путь материалов и свободное место на задействованных дисках. Лучший вариант поставь первым и кратко объясни выбор. Предложи ответить номером или указать свои пути. При показе вариантов уточни, что при ответе только путём игры для материалов будет использована папка первого варианта.
4. **Остановись и дождись ответа**, даже если доступен один вариант. Если пути недоступны или места мало, объясни причину и предложи исправленный вариант на выбор. Если пользователь выбрал проверку существующей установки, перейди к этапу 5 без скачивания.

### После выбора

Подставь согласованные абсолютные пути вместо двух меток. Переменная $root обозначает папку материалов, $dest — папку готовой игры. В следующих блоках используй те же значения, в новой сессии PowerShell восстанови переменные и рабочую папку.

~~~powershell
$root = '<папка материалов>'
$dest = '<папка игры>'
if ($root.Contains('<') -or $dest.Contains('<')) { throw 'Select both paths first' }
$root = [IO.Path]::GetFullPath($root).TrimEnd('\')
$dest = [IO.Path]::GetFullPath($dest).TrimEnd('\')
if (($root + '\').StartsWith($dest + '\', [StringComparison]::OrdinalIgnoreCase) -or
    ($dest + '\').StartsWith($root + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Use separate folders' }
if (Test-Path -LiteralPath $dest) {
  if (!(Test-Path -LiteralPath $dest -PathType Container) -or
      (Get-ChildItem -LiteralPath $dest -Force -ErrorAction Stop | Select-Object -First 1)) { throw 'Destination occupied' }
}
$tools = Join-Path $root 'recompiler'
$data = Join-Path $root 'game data'
New-Item -ItemType Directory -Force -Path $tools,$data -ErrorAction Stop | Out-Null
Set-Location -LiteralPath $root
~~~

## 2. Загрузка

Если локальный поиск уже выполнен, используй его результат. Не проси повторно подтвердить отсутствие файлов. Сохрани подходящие файлы и загружай только недостающие. Если источник недоступен, сообщи, какой именно шаг заблокирован, и продолжай независимую подготовку.

При установке с нуля в браузере скачай четыре файла по ссылкам ниже либо используй блок PowerShell. Если браузер скачал файл в «Загрузки», помести его в указанную папку, сохранив имя.

| Файл | Куда сохранить | Источник |
|---|---|---|
| Time-Crisis-4-Windows-Setup.exe | recompiler | [Релиз GitHub](https://github.com/davidptrssvea/Time-Crisis-4-Recomp/releases/tag/v0.2.18) — версия 0.2.18, раздел Assets |
| [timecrs4.zip](https://mdk.cab/download/split/timecrs4.zip) | game data | MDK, Split set |
| [sys256.zip](https://mdk.cab/download/split/sys256.zip) | game data | MDK, BIOS/device |
| [tsf1-ha.chd](https://mdk.cab/download/chd/timecrs4/tsf1-ha.chd) | game data | MDK, CHD, 1 914 678 745 байт |

[Страница MDK для Time Crisis 4 World](https://mdk.cab/game/timecrs4) содержит все три позиции в Download Details. Используй игровые данные и BIOS, на которые у тебя есть права. GitHub поставляет только инструменты.

### Если загрузка зависает после 16 КБ

Пример адреса HTTP-прокси v2rayN — http://127.0.0.1:10808. Проверь в настройках своего клиента фактический порт HTTP или Mixed и убедись, что mdk.cab идёт через VPN. Для браузера достаточно направить этот сайт через VPN. Для PowerShell задай адрес в переменной $proxy ниже. Если прямой доступ работает, оставь пустую строку. Системные настройки прокси менять не нужно.

### Автоматическая загрузка через PowerShell

Скрипт находит релиз по версии, сохраняет незавершённые загрузки с расширением .part и при повторном запуске продолжает их. Если GitHub недоступен, скачай установщик вручную по ссылке выше и повтори блок.

~~~powershell
$proxy = ''  # пример для v2rayN: 'http://127.0.0.1:10808'
function Save-TC4Download($url, $file, $sha256, $useProxy) {
  $options = @()
  if ($useProxy -and $proxy) { $options = @('--proxy', $proxy) }
  if (!(Test-Path -LiteralPath $file)) {
    curl.exe @options -fL --connect-timeout 20 --speed-limit 1024 --speed-time 45 --retry 3 -C - -o "$file.part" $url
    if ($LASTEXITCODE -ne 0) { throw "Download failed: $url" }
    if ((Get-FileHash -LiteralPath "$file.part" -Algorithm SHA256 -ErrorAction Stop).Hash -ne $sha256) { throw "SHA-256 mismatch: $file.part" }
    Move-Item -LiteralPath "$file.part" -Destination $file -ErrorAction Stop
  }
  if ((Get-FileHash -LiteralPath $file -Algorithm SHA256 -ErrorAction Stop).Hash -ne $sha256) { throw "SHA-256 mismatch: $file" }
  Write-Output "OK $file"
}
$setup = Join-Path $tools 'Time-Crisis-4-Windows-Setup.exe'
if (!(Test-Path -LiteralPath $setup)) {
  $api = 'https://api.github.com/repos/davidptrssvea/Time-Crisis-4-Recomp/releases/tags/v0.2.18'
  $release = (Invoke-RestMethod $api -ErrorAction Stop) | Where-Object { $_.tag_name -in 'v0.2.18','0.2.18' } | Select-Object -First 1
  $asset = $release.assets | Where-Object name -eq 'Time-Crisis-4-Windows-Setup.exe'
  if (!$asset.browser_download_url) { throw 'Find release 0.2.18 in GitHub Releases' }
  Save-TC4Download $asset.browser_download_url $setup 'B817AADAB578CA33D7644E61AC238F6F12BFEB4938AC17370A5F7F2169B4B973' $false
}
$base = 'https://mdk.cab/download'
Save-TC4Download "$base/split/timecrs4.zip" "$data\timecrs4.zip" '95E37EAB57B4DE65C872FC45C9C7679C554335B05CF6299F4FDADEE409F39649' $true
Save-TC4Download "$base/split/sys256.zip" "$data\sys256.zip" 'DCA31E0839B94F0BF9D83CED74E4EB5612A5AED12DF82D036F5A8C2ACDAF3A5B' $true
Save-TC4Download "$base/chd/timecrs4/tsf1-ha.chd" "$data\tsf1-ha.chd" '2538A37BC48CF8E83F29781D152B956CA28535278EE081B46E7832BAE9C5C82C' $true
~~~

## 3. Распаковка и проверка

Из timecrs4.zip извлеки tsf1002-na-a.ic002, из sys256.zip — r27v1602f.8g. Оба файла должны лежать рядом с tsf1-ha.chd прямо в game data. Файл с суффиксом _spr не заменяет основную карту. Образ CHD оставь как есть. Для автоматической распаковки выполни блок ниже.

~~~powershell
Add-Type -AssemblyName System.IO.Compression.FileSystem
$cards = @{'timecrs4.zip'='tsf1002-na-a.ic002'; 'sys256.zip'='r27v1602f.8g'}
foreach ($archive in $cards.Keys) {
  $name = $cards[$archive]
  $out = Join-Path $data $name
  if (Test-Path -LiteralPath $out) { continue }
  $zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $data $archive))
  try {
    $entry = $zip.GetEntry($name)
    if (!$entry) { throw "Missing $name in $archive" }
    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$out)
  } finally { $zip.Dispose() }
}
~~~

Сверь SHA-256 с файлами, использованными при успешной установке версии 0.2.18. У другой версии установщика будет другая сумма.

~~~powershell
Set-Location -LiteralPath $root
$expected = @{
  'recompiler\Time-Crisis-4-Windows-Setup.exe' = 'B817AADAB578CA33D7644E61AC238F6F12BFEB4938AC17370A5F7F2169B4B973'
  'game data\tsf1-ha.chd' = '2538A37BC48CF8E83F29781D152B956CA28535278EE081B46E7832BAE9C5C82C'
  'game data\tsf1002-na-a.ic002' = 'B81D8224EC59C526F48B8131F1DB5500C41BBAF4642EF5872878DC56FC22EE64'
  'game data\r27v1602f.8g' = '5EC8CACDC07583691E12D8260BE8359C43980429EDD455878508FAA5D0644ED0'
}
foreach ($name in $expected.Keys) {
  $path = Join-Path $root $name
  $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256 -ErrorAction Stop).Hash
  if ($hash -ne $expected[$name]) { throw "SHA-256 mismatch: $name" }
  Write-Output "OK $name"
}
~~~

При несовпадении проверь версию и источник. Сохрани проблемный файл под другим именем и скачай заново. Продолжай после четырёх строк OK.

## 4. Установка и запуск

1. Запустите recompiler\Time-Crisis-4-Windows-Setup.exe.
2. В поле **Arcade dump** выберите папку **game data** по пути из $data. Если установщик попросит BIOS, нажмите **Choose BIOS** и выберите r27v1602f.8g из этой папки.
3. В **Install location** укажите выбранный путь из $dest. Если папка уже занята, вернитесь к выбору пути.
4. Нажмите **Install** и дождитесь **Installation complete**. Сборка занимает несколько минут. Временная папка .tc4-… рядом с местом установки создаётся автоматически. Не удаляйте её во время работы.
5. Нажмите **Launch** или запустите **Play Time Crisis 4.exe** в папке установленной игры. Лаунчер создаётся автоматически. Переносить EXE вручную не требуется. Игра также доступна в меню «Пуск».

### Первая игра

В лаунчере выберите **Solo** и мышь. В игре нажмите **5** для монеты, затем **Enter** для старта и выберите **Solo Play**. Мышь управляет прицелом, левая кнопка стреляет, правая работает как педаль. Удерживайте педаль, чтобы выйти из укрытия, отпустите для перезарядки.

## 5. Проверка после установки

Используй выбранный $dest. При проверке существующей установки задай $dest равным полному пути найденной папки игры.

~~~powershell
$launcher = Join-Path $dest 'Play Time Crisis 4.exe'
if (!(Test-Path -LiteralPath $launcher -PathType Leaf)) { throw "Missing: $launcher" }
$disk = Get-FileHash -LiteralPath (Join-Path $dest 'disk.chd') -Algorithm SHA256 -ErrorAction Stop
if ($disk.Hash -ne '2538A37BC48CF8E83F29781D152B956CA28535278EE081B46E7832BAE9C5C82C') { throw 'disk.chd mismatch' }
Write-Output "OK $launcher and disk.chd"
~~~

Проверь, что установщик сообщил **Installation complete**. В translation.log сообщения unhandled-instruction могут встречаться и при успешной сборке. При ошибке открой **Open log** и проверь последние сообщения.

[Инструкция проекта на GitHub](https://github.com/davidptrssvea/Time-Crisis-4-Recomp#installation) · [Релизы](https://github.com/davidptrssvea/Time-Crisis-4-Recomp/releases)
