#!/bin/bash

set -euxo pipefail

ci_build_dir=$SMALLTALK_CI_BUILD
package_dir="$PROJECT_NAME-$PLATFORM"
vm_dir="$(dirname "$(cat "$SMALLTALK_CI_VM")")/pharo-vm"

if [ -z "${BUILD_DATE:-}" ]; then
    echo "ERROR: BUILD_DATE environment variable must be set and non-empty." >&2
    exit 1
fi

mkdir -p "$package_dir/image"

ditto $vm_dir $package_dir

cp $ci_build_dir/TravisCI.image $package_dir/image/$PROJECT_NAME.image
cp $ci_build_dir/TravisCI.changes $package_dir/image/$PROJECT_NAME.changes
cp $ci_build_dir/*.sources $package_dir/image

if [[ "$REPOSITORY_NAME" == "class-editor" || "$REPOSITORY_NAME" == "plugins" ]]; then
    echo "Packaging specifications for $REPOSITORY_NAME..."
    if [ -d "$ci_build_dir/specs" ]; then
        cp -r "$ci_build_dir/specs" "$package_dir/image/specs"
    else
        git clone --depth 1 https://github.com/OpenPonk/specs-repository.git "$package_dir/image/specs"
    fi
    rm -rf "$package_dir/image/specs/.git"
fi

bash "ci-scripts/.github/scripts/bundle-user-guide.sh" "$ci_build_dir" "$package_dir/image/docs/user-guide" "$REPOSITORY_NAME"

cat << EOF > $package_dir/$PROJECT_NAME
#!/bin/bash
xattr -r -d com.apple.quarantine "\`dirname "\$0"\`"
"\`dirname "\$0"\`/Pharo.app/Contents/MacOS/Pharo" "\`dirname "\$0"\`/image/$PROJECT_NAME.image"
EOF

chmod a+rx $package_dir/$PROJECT_NAME

cat << EOF > $package_dir/README.txt
# Installation

OpenPonk scripts are not signed and when you download OpenPonk, all the files become quarantined.
It means all the files have attribute com.apple.quarantine that has to be removed. To do that:

1) Open Terminal
2) Navigate to the unzipped directory (with file $PROJECT_NAME)
3) Run: 'xattr -d com.apple.quarantine $PROJECT_NAME'
4) Double click $PROJECT_NAME (Unix executable script)

The $PROJECT_NAME script should remove the quarantine attribute from all the other files and open the OpenPonk application.
If there is a window asking to receive keystrokes, you may Deny it

# Opening

1) Double click $PROJECT_NAME (Unix executable script)

EOF

cat "ci-scripts/.github/scripts/readmecommon.txt" >> "$package_dir/README.txt"

$vm_dir/Pharo.app/Contents/MacOS/Pharo --headless $package_dir/image/$PROJECT_NAME.image eval --save "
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
    buildDate: '$BUILD_DATE' asDateAndTime;
    yourself)"

ditto -ck --keepParent --rsrc $package_dir $PROJECT_NAME-$PLATFORM-$VERSION.zip