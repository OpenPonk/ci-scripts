$ci_build_dir="$home\.smalltalkCI\_builds"

$REPOSITORY_NAME=$Env:REPOSITORY_NAME
$PROJECT_NAME=$Env:PROJECT_NAME
$PLATFORM=$Env:PLATFORM
$VERSION=$Env:VERSION
$RUN_ID=$Env:RUN_ID

if ([string]::IsNullOrWhiteSpace($Env:BUILD_DATE)) {
    Write-Error "ERROR: BUILD_DATE environment variable must be set and non-empty."
    exit 1
}
$BUILD_DATE = $Env:BUILD_DATE

$package_dir="$PROJECT_NAME-$PLATFORM"

if ([string]::IsNullOrWhiteSpace($Env:VM_DIR)) {
    Write-Error "ERROR: VM_DIR environment variable must be set and non-empty."
    exit 1
}
$vm_dir = Join-Path $Env:VM_DIR "pharo-vm"

echo "Preparing files and directories..."

mkdir $package_dir
mkdir $package_dir/image
mkdir $package_dir/Pharo

cp $ci_build_dir/TravisCI.image $package_dir/image/$PROJECT_NAME.image
cp $ci_build_dir/TravisCI.changes $package_dir/image/$PROJECT_NAME.changes
cp $ci_build_dir/*.sources $package_dir/image

if ($REPOSITORY_NAME -eq "class-editor" -or $REPOSITORY_NAME -eq "plugins") {
    Write-Host "Packaging specifications for $REPOSITORY_NAME..."
    $ci_specs_dir = Join-Path $ci_build_dir "specs"
    if (Test-Path -LiteralPath $ci_specs_dir -PathType Container) {
        Copy-Item -LiteralPath $ci_specs_dir -Destination "$package_dir/image/specs" -Recurse -Force
    } else {
        git clone --depth 1 https://github.com/OpenPonk/specs-repository.git "$package_dir/image/specs"
    }
    if (Test-Path -LiteralPath "$package_dir/image/specs/.git") {
        Remove-Item -Recurse -Force "$package_dir/image/specs/.git"
    }
}

function Copy-UserGuideTree {
    param(
        [Parameter(Mandatory = $true)][string]$Label,
        [Parameter(Mandatory = $true)][string]$SourceDir,
        [Parameter(Mandatory = $true)][string]$TargetDir
    )
    Write-Host "  + $Label"
    $resolvedSource = (Resolve-Path -LiteralPath $SourceDir).Path
    Get-ChildItem -LiteralPath $resolvedSource -Recurse -File | ForEach-Object {
        $relativePath = $_.FullName.Substring($resolvedSource.Length).TrimStart('\', '/')
        $destFile = Join-Path $TargetDir $relativePath
        $destParent = Split-Path -Path $destFile -Parent
        if (-not (Test-Path -LiteralPath $destParent)) {
            New-Item -ItemType Directory -Path $destParent -Force | Out-Null
        }
        Copy-Item -LiteralPath $_.FullName -Destination $destFile -Force -ErrorAction Stop
    }
}

$docs_target = "$package_dir/image/docs/user-guide"
$iceberg_dir = Join-Path $ci_build_dir "pharo-local\iceberg"
$workspace_docs = Join-Path (Get-Location).Path "docs\user-guide"
$repo_name_lower = if ($REPOSITORY_NAME) { $REPOSITORY_NAME.ToLowerInvariant() } else { "" }

New-Item -ItemType Directory -Path $docs_target -Force | Out-Null
Write-Host "Packaging user guide into $docs_target..."

$openponk_org_dirs = @()
if (Test-Path -LiteralPath $iceberg_dir) {
    $openponk_org_dirs = @(Get-ChildItem -LiteralPath $iceberg_dir -Directory |
        Where-Object { $_.Name.ToLowerInvariant() -eq "openponk" } |
        Sort-Object Name)
}

if ($repo_name_lower -eq "openponk" -and (Test-Path -LiteralPath $workspace_docs)) {
    Copy-UserGuideTree -Label "openponk (workspace)" -SourceDir $workspace_docs -TargetDir $docs_target
} else {
    foreach ($org_dir in $openponk_org_dirs) {
        $core_repo = Get-ChildItem -LiteralPath $org_dir.FullName -Directory |
            Where-Object { $_.Name.ToLowerInvariant() -eq "openponk" } |
            Sort-Object Name |
            Select-Object -First 1
        if ($core_repo) {
            $core_docs = Join-Path $core_repo.FullName "docs\user-guide"
            if (Test-Path -LiteralPath $core_docs) {
                Copy-UserGuideTree -Label "$($core_repo.Name) (iceberg)" -SourceDir $core_docs -TargetDir $docs_target
                break
            }
        }
    }
}

foreach ($org_dir in $openponk_org_dirs) {
    Get-ChildItem -LiteralPath $org_dir.FullName -Directory | Sort-Object Name | ForEach-Object {
        $dep_name_lower = $_.Name.ToLowerInvariant()
        if ($dep_name_lower -eq "openponk" -or ($repo_name_lower -and $dep_name_lower -eq $repo_name_lower)) {
            return
        }
        $dep_docs = Join-Path $_.FullName "docs\user-guide"
        if (Test-Path -LiteralPath $dep_docs) {
            Copy-UserGuideTree -Label "$($_.Name) (iceberg)" -SourceDir $dep_docs -TargetDir $docs_target
        }
    }
}

if ($repo_name_lower -ne "openponk" -and (Test-Path -LiteralPath $workspace_docs)) {
    $ws_label = if ($REPOSITORY_NAME) { "$REPOSITORY_NAME (workspace)" } else { "workspace" }
    Copy-UserGuideTree -Label $ws_label -SourceDir $workspace_docs -TargetDir $docs_target
}

$toc_path = Join-Path $docs_target "toc.json"
if (-not (Test-Path -LiteralPath $toc_path -PathType Leaf)) {
    Write-Error "ERROR: Expected bundled user guide manifest '$toc_path' is missing."
    if (Test-Path -LiteralPath $iceberg_dir) {
        Write-Host "Contents of ${iceberg_dir}:"
        Get-ChildItem -LiteralPath $iceberg_dir -Directory -Recurse -Depth 1 | Sort-Object FullName | ForEach-Object { Write-Host "  $($_.FullName)" }
    } else {
        Write-Host "Iceberg directory does not exist: $iceberg_dir"
    }
    exit 1
}

$total_docs_files = @(Get-ChildItem -LiteralPath $docs_target -Recurse -File).Count
$notations_dir = Join-Path $docs_target "notations"
$notation_count = if (Test-Path -LiteralPath $notations_dir) {
    @(Get-ChildItem -LiteralPath $notations_dir -File -Filter "*.json").Count
} else {
    0
}
Write-Host "Bundled user guide: $total_docs_files file(s), $notation_count notation manifest(s)."

cp $vm_dir/*.dll $package_dir/Pharo
cp $vm_dir/Pharo.exe $package_dir/Pharo
cp $vm_dir/PharoConsole.exe $package_dir/Pharo

echo "Building README..."

"@echo off
start `"`" `"%~dp0Pharo\Pharo.exe`" `"%~dp0image\$PROJECT_NAME.image`"" | set-content "$package_dir/$PROJECT_NAME.bat"

". `"`$PSScriptRoot\Pharo\Pharo.exe`" `"`$PSScriptRoot\image\$PROJECT_NAME.image`"" | set-content "$package_dir/$PROJECT_NAME.ps1"

"# Installation and Opening

Open using $PROJECT_NAME.bat.

Opening may take several seconds. If OpenPonk becomes unresponsive almost immediately and keeps increasing memory usage quickly, try opening by right-clicking $PROJECT_NAME.ps1 and `"Run with powershell`"

" | Set-Content "$package_dir/README.txt"

Get-Content -Path "ci-scripts\.github\scripts\readmecommon.txt" | Add-Content -Path "$package_dir/README.txt"

echo "Saving OPVersion..."

& $vm_dir/PharoConsole.exe --headless $package_dir/image/$PROJECT_NAME.image eval --save "
PharoOptionsHandler shouldIgnorePreferences: true.
Smalltalk at: #ZnClient ifPresent: [ :cls |
    cls allInstances do: [ :each | [ each close ] on: Error do: [ ] ] ].
Smalltalk at: #ZdcPluginSSLSession ifPresent: [ :cls |
    cls allInstances do: [ :session |
        [ session destroy ] on: Error, PrimitiveFailed do: [ ].
        session instVarNamed: #handle put: nil ] ].
OPVersion current: (OPVersion new 
    repositoryName: '$REPOSITORY_NAME'; 
    releaseName: '$VERSION';
    githubWorkflowRunId: $RUN_ID;
    buildDate: (DateAndTime fromString: '$BUILD_DATE');
    yourself)"

echo "Packaging zip archive..."

Compress-Archive -Path $package_dir -DestinationPath "$PROJECT_NAME-$PLATFORM-$VERSION.zip"