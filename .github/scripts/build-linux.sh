#!/bin/bash

set -euxo pipefail

ci_build_dir=$SMALLTALK_CI_BUILD
package_dir="$PROJECT_NAME-$PLATFORM"

if [ -z "${BUILD_DATE:-}" ]; then
    echo "ERROR: BUILD_DATE environment variable must be set and non-empty." >&2
    exit 1
fi

if [ -z "${VM_DIR:-}" ]; then
    echo "ERROR: VM_DIR environment variable must be set and non-empty." >&2
    exit 1
fi
vm_dir="$VM_DIR/pharo-vm"

mkdir -p "$package_dir/image"
mkdir -p "$package_dir/pharo"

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

cp -r $vm_dir/bin $package_dir/pharo/bin
cp -r $vm_dir/lib $package_dir/pharo/lib

cat << EOF > $package_dir/$PROJECT_NAME
#!/bin/bash
\`dirname "\$0"\`/pharo/bin/pharo \`dirname "\$0"\`/image/$PROJECT_NAME.image
EOF

cat << EOF > $package_dir/$PROJECT_NAME-pharo-ui
#!/bin/bash
pharo-ui \`dirname "\$0"\`/image/$PROJECT_NAME.image
EOF

cat << EOF > $package_dir/README.txt
# Installation and Opening

To run OpenPonk on Debian-based, Ubuntu-based and possibly other Linux distros, simply use $PROJECT_NAME executable.

## In case of errors/exceptions

OpenPonk might encounter some error when used with some Linux distros. In that case, installation of Pharo programming language is required (sudo privileges needed).

	1. Open Pharo builds website: https://software.opensuse.org//download.html?project=devel:languages:pharo:stable&package=pharo-ui
	2. Select your Linux distribution.
	3. Select "Add repository and install manually".
	4. Follow shown instructions and execute each bash command in terminal - one line at a time.
 		You might need to prepend "sudo" before each line.
 		If your distro version does not match the given options, try manually updating the version number/name in the code.

After Pharo is installed, you may run OpenPonk using $PROJECT_NAME-pharo-ui executable.

EOF

cat "ci-scripts/.github/scripts/readmecommon.txt" >> "$package_dir/README.txt"

chmod a+rx $package_dir/$PROJECT_NAME $package_dir/$PROJECT_NAME-pharo-ui

"$vm_dir/bin/pharo" --headless $package_dir/image/$PROJECT_NAME.image eval --save "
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

zip -qr $PROJECT_NAME-$PLATFORM-$VERSION.zip $package_dir