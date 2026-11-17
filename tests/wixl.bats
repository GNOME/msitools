#!/usr/bin/env bats

load common

@test "wixl - invalid command line" {
  run "$wixl"
  [ "$status" -eq 1 ]
  run "$wixl" out.msi foo.wxs
  [ "$status" -eq 1 ]
  run "$wixl" -o out.msi
  [ "$status" -eq 1 ]
  run "$wixl" -E
  [ "$status" -eq 1 ]
  run "$wixl" -D
  [ "$status" -eq 1 ]
  run "$wixl" -E -o out.msi
  [ "$status" -eq 1 ]
  run test -f out.msi
  [ "$status" -eq 1 ]
}

@test "wixl - WiX tutorial SampleFirst" {
  cd wixl
  run "$wixl" -o out.msi SampleFirst.wxs
  [ "$status" -eq 0 ]
  # FIXME: add tons of tests on out.msi
  test -f out.msi
}

@test "wixl - SampleUser" {
  cd wixl
  run "$wixl" -o out.msi SampleUser.wxs
  [ "$status" -eq 0 ]
  # FIXME: add tons of tests on out.msi
  test -f out.msi
}

@test "wixl - SampleMachine" {
  cd wixl
  run "$wixl" -o out.msi SampleMachine.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Property
  echo "$output" | grep -q 'ALLUSERS	1'
}

@test "wixl - stable component GUIDs" {
  cd wixl
  run "$wixl" -o out.msi ComponentGUID.wxs
  run "$msiinfo" export -s out.msi Component
  echo "$output" > /tmp/out
  out=$(echo "$output" | sed 's/reg\w*'// | sort | grep INSERT)
  exp="INSERT INTO \`Component\` (\`Component\`, \`ComponentId\`, \`Directory_\`, \`Attributes\`, \`KeyPath\`) VALUES ('MainExecutable', '{0E066A5A-AE0E-5F43-B984-F6C685AF13F0}', 'INSTALLDIR', 0, 'FoobarEXE')
INSERT INTO \`Component\` (\`Component\`, \`ComponentId\`, \`Directory_\`, \`Attributes\`, \`KeyPath\`) VALUES ('Manual', '{BE256176-257D-5ACD-902D-801F8E305172}', 'INSTALLDIR', 0, 'Manual')
INSERT INTO \`Component\` (\`Component\`, \`ComponentId\`, \`Directory_\`, \`Attributes\`, \`KeyPath\`) VALUES ('ProgramMenuDir', '{F47E26A5-C6A8-57BA-B6B5-CB2AE74E5256}', 'ProgramMenuDir', 4, '')"
  [ "$out" = "$exp" ]
}

@test "wixl - WiX tutorial SampleFragment" {
  cd wixl
  run "$wixl" -o out.msi SampleFragment.wxs Manual.wxs
  test -f out.msi
}

@test "wixl - Feature in Fragment and FeatureRef" {
  cd wixl
  mkdir -p SourceDir
  echo "hello" > SourceDir/hello.txt
  cat >feature.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Fragment>
    <Feature Id="Extra" Title="Extra" Level="2">
      <ComponentRef Id="C1" />
    </Feature>
    <FeatureRef Id="Extra">
      <ComponentRef Id="C1" />
      <ComponentRef Id="C2" />
    </FeatureRef>
  </Fragment>
</Wix>
EOF
  cat >main.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/hello.txt" KeyPath="yes" />
          </Component>
          <Component Id="C2" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD472">
            <File Id="F2" Source="SourceDir/hello.txt" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
    <FeatureRef Id="Extra" />
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi feature.wxs main.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi Feature
  [ "$status" -eq 0 ]
  echo "$output" | grep -q $'^Main\t'
  echo "$output" | grep -q $'^Extra\t'

  run "$msiinfo" export out.msi FeatureComponents
  [ "$status" -eq 0 ]
  echo "$output" | grep -q $'^Extra\tC2'
}

@test "wixl - preprocessor variables" {
  cd wixl
  export MY_VAR="Hello!"
  cat >variables.wxs <<EOF
<?xml version="1.0"?>
<?define Version = "0.2.0"?>
<?define UpgradeCode = "ABCDDCBA-8392-0202-1993-199374829923"?>
<Wix xmlns='http://schemas.microsoft.com/wix/2006/wi'>
   <Property Id="Id0" Value="\$(var.UpgradeCode)"/>
   <Property Id="Id0.1" Value="$\$(var.UpgradeCode)"/>
   <Property Id="Id0.2" Value="$$\$(var.UpgradeCode)"/>
   <?define UpgradeCode = "ABCDDCBA-8392-0202-1993-199374829924"?>
   <Property Id="Id2" Value="\$(var.UpgradeCode)"/>
   <Property Id="Id3" Value="\$(var.Version)"/>
   <?define A = "A"?><?define B = "B"?>
   <Property Id="IdAB" Value="\$(var.A)\$(var.B)"/>
   <Property Id="IdHello" Value="\$(env.MY_VAR)"/>
   <Property Id="IdSys" Value="(\$(sys.SOURCEFILEDIR))foo"/>
</Wix>
EOF
  run "$wixl" -E variables.wxs

  read -d '' exp <<EOF || true
<?xml version="1.0"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Property Id="Id0" Value="ABCDDCBA-8392-0202-1993-199374829923"/>
  <Property Id="Id0.1" Value="\$ABCDDCBA-8392-0202-1993-199374829923"/>
  <Property Id="Id0.2" Value="$$ABCDDCBA-8392-0202-1993-199374829923"/>
  <Property Id="Id2" Value="ABCDDCBA-8392-0202-1993-199374829924"/>
  <Property Id="Id3" Value="0.2.0"/>
  <Property Id="IdAB" Value="AB"/>
  <Property Id="IdHello" Value="Hello!"/>
  <Property Id="IdSys" Value="(variables.wxs)foo"/>
</Wix>
EOF
  [ "$output" = "$exp" ]

  cat >variables.wxs <<EOF
<?xml version="1.0"?>
<Wix xmlns='http://schemas.microsoft.com/wix/2006/wi'>
  <Property Id="Id\$(var.Foo)" Value="\$(var.Foo)"/>
  <Property Id="Id\$(var.Zig)" Value="\$(var.Zig)"/>
</Wix>
EOF
  run "$wixl" -E variables.wxs -D Foo -D Zig=Zag
  read -d '' exp <<EOF || true
<?xml version="1.0"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Property Id="Id1" Value="1"/>
  <Property Id="IdZag" Value="Zag"/>
</Wix>
EOF
  [ "$output" = "$exp" ]
}

@test "wixl - preprocessor include & condition" {
  cd wixl
  run "$wixl" -o out.msi IncludeTest.wxs
  [ "$output" = "IncludeWarn.wxi:3: warning: IncludeWarn is included" ]
  run "$wixl" -D Bar -o out.msi IncludeTest.wxs
  [ "$output" = "IncludeTest.wxs:11: warning: Bar" ]
  run "$wixl" -D Foo -o out.msi IncludeTest.wxs
  [ "$output" = "IncludeTest.wxs:4: warning: Foo" ]
  run "$wixl" -o out.msi arch-condition.wxs
  [ "$output" = "arch-condition.wxs:12: warning: no" ]
  test -f out.msi
}

@test "wixl - quoted preprocessor include" {
  cd wixl
  cat >quoted.wxi <<EOF
<?xml version="1.0"?>
<Include xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <?define Greeting="hello"?>
</Include>
EOF
  cat >quoted.wxs <<EOF
<?xml version="1.0"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <?include "quoted.wxi"?>
  <?ifdef Greeting?>
  <Property Id="GreetingDefined" Value="yes"/>
  <?endif?>
  <Property Id="Greeting" Value="\$(var.Greeting)"/>
</Wix>
EOF
  run "$wixl" -E quoted.wxs
  [ "$status" -eq 0 ]
  echo "$output" | grep -q 'Value="hello"'
  echo "$output" | grep -q 'Id="GreetingDefined"'
}

@test "wixl - preprocessor condition evaluator" {
  cd wixl
  export FOO="bar"
  cat >conditions.wxs <<'EOF'
<?xml version="1.0"?>
<Wix xmlns='http://schemas.microsoft.com/wix/2006/wi'>
  <?if 1?><Property Id="c_true" Value="1"/><?endif?>
  <?if 0?><Property Id="c_false" Value="1"/><?endif?>
  <?if not 1?><Property Id="c_not" Value="1"/><?endif?>
  <?if not not 1?><Property Id="c_notnot" Value="1"/><?endif?>
  <?if (1 = 1)?><Property Id="c_num_eq" Value="1"/><?endif?>
  <?if 1 != 2?><Property Id="c_num_ne" Value="1"/><?endif?>
  <?if 1 < 2?><Property Id="c_lt" Value="1"/><?endif?>
  <?if 2 <= 2?><Property Id="c_lte" Value="1"/><?endif?>
  <?if 2 >= 2?><Property Id="c_gte" Value="1"/><?endif?>
  <?if 2 > 1?><Property Id="c_gt" Value="1"/><?endif?>
  <?if "foo" = "foo"?><Property Id="c_str_eq" Value="1"/><?endif?>
  <?if "foo" = "bar"?><Property Id="c_str_ne" Value="1"/><?endif?>
  <?if "foo" ~= "fOo"?><Property Id="c_str_case" Value="1"/><?endif?>
  <?if 0 and 1?><Property Id="c_and" Value="1"/><?endif?>
  <?if 0 or 1?><Property Id="c_or" Value="1"/><?endif?>
  <?if not (1 != 2) or (1 != 2)?><Property Id="c_combo" Value="1"/><?endif?>
  <?if $(env.FOO) = "bar"?><Property Id="c_env" Value="1"/><?endif?>
</Wix>
EOF
  run "$wixl" -E conditions.wxs
  [ "$status" -eq 0 ]
  for id in c_true c_notnot c_num_eq c_num_ne c_lt c_lte c_gte c_gt c_str_eq c_str_case c_or c_combo c_env; do
    echo "$output" | grep -q "Id=\"$id\""
  done
  for id in c_false c_not c_str_ne c_and; do
    [[ "$output" != *"Id=\"$id\""* ]]
  done
}

@test "wixl - preprocessor foreach" {
  cd wixl
  cat >foreach.wxs <<'EOF'
<?xml version="1.0"?>
<Wix xmlns='http://schemas.microsoft.com/wix/2006/wi'>
  <?define LcidList = "1033;1041;1055"?>
  <?foreach LCID in 1033;1041;1055?>
  <Property Id="Direct$(var.LCID)" Value="$(var.LCID)"/>
  <?endforeach?>
  <?foreach var.LCID in $(var.LcidList)?>
  <Property Id="List$(var.LCID)" Value="$(var.LCID)"/>
  <?endforeach?>
  <?foreach A in a;b?>
  <?foreach B in 1;2?>
  <Property Id="Nested$(var.A)$(var.B)" Value="$(var.A)$(var.B)"/>
  <?endforeach?>
  <?endforeach?>
  <?if 0?>
  <?foreach X in hidden?>
  <Property Id="Hidden$(var.X)" Value="$(var.X)"/>
  <?endforeach?>
  <?endif?>
  <?foreach X in a;b?>
  <?ifdef Seen?>
  <Property Id="Leaked$(var.X)" Value="$(var.Seen)"/>
  <?endif?>
  <?define Seen = $(var.X)?>
  <?endforeach?>
</Wix>
EOF
  run "$wixl" -E foreach.wxs
  [ "$status" -eq 0 ]

  for id in Direct1033 Direct1041 Direct1055 List1033 List1041 List1055 \
            Nesteda1 Nesteda2 Nestedb1 Nestedb2; do
    echo "$output" | grep -q "Id=\"$id\""
  done
  [ "$(echo "$output" | grep -c 'Id="Direct')" -eq 3 ]
  [ "$(echo "$output" | grep -c 'Id="List')" -eq 3 ]
  [ "$(echo "$output" | grep -c 'Id="Nested')" -eq 4 ]
  [[ "$output" != *'Id="Hidden'* ]]
  [[ "$output" != *'Id="Leaked'* ]]

  cat >missing.wxs <<'EOF'
<?xml version="1.0"?>
<Wix xmlns='http://schemas.microsoft.com/wix/2006/wi'>
  <?foreach X in a?>
  <Property Id="$(var.X)" Value="$(var.X)"/>
</Wix>
EOF
  run "$wixl" -E missing.wxs
  [ "$status" -ne 0 ]
  echo "$output" | grep -F "Missing endforeach"
}

@test "wixl - system include directory" {
  cd wixl
  cat >include.wxs <<EOF
<?xml version='1.0' encoding='windows-1252'?>
<Wix xmlns='http://schemas.microsoft.com/wix/2006/wi'>
  <?include zlib.wxi ?>
</Wix>
EOF
  run "$wixl" --wxidir "$SRCDIR/data/wixl" -E include.wxs -D SourceDir=foo -D Win64=no
  echo "$output" | grep -F zlib1.dll
}

@test "wixl - ARP example" {
  cd wixl
  run "$wixl" -o out.msi test-arp.wxs
  test -f out.msi
}

@test "wixl - Binary/CustomAction" {
  cd wixl
  run "$wixl" -o out.msi binary.wxs
  test -f out.msi
}

@test "wixl - Error CustomAction" {
  cd wixl
  run "$wixl" -o out.msi custom-action-error.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi CustomAction
  # Type 19 is msidbCustomActionTypeTextData: display Target as an error message
  [ "$(echo "$output" | tr -d '\r' | grep '^AbortInstall' | cut -f1-4)" = "$(printf 'AbortInstall\t19\t\tInstallation aborted by custom action.')" ]

  # Execute/Return/Impersonate are ignored for error actions, like WiX
  sed 's|Error="Installation aborted by custom action."|Error="Installation aborted by custom action." Execute="deferred" Return="ignore" Impersonate="no"|' custom-action-error.wxs > error-flags.wxs
  run "$wixl" -o flags.msi error-flags.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export flags.msi CustomAction
  [ "$(echo "$output" | tr -d '\r' | grep '^AbortInstall' | cut -f1-4)" = "$(printf 'AbortInstall\t19\t\tInstallation aborted by custom action.')" ]

  # WiX rejects Error combined with another action source
  sed 's|Error="Installation aborted by custom action."|Error="Installation aborted by custom action." Property="SomeProp"|' custom-action-error.wxs > error-conflict.wxs
  run "$wixl" -o conflict.msi error-conflict.wxs
  [ "$status" -ne 0 ]
}

@test "wixl - script CustomAction sourced from a Property" {
  cd wixl
  run "$wixl" -o out.msi custom-action-script-property.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi CustomAction
  # Type 53/54: JScript/VBScript stored in the Property named by Source,
  # entry point named by Target.
  [ "$(echo "$output" | tr -d '\r' | grep '^RunVBScript' | cut -f1-4)" = "$(printf 'RunVBScript\t54\tVBScriptText\tEntry')" ]
  [ "$(echo "$output" | tr -d '\r' | grep '^RunJScript' | cut -f1-4)" = "$(printf 'RunJScript\t53\tJScriptText\tEntry')" ]
}

@test "wixl - FileKey CustomAction" {
  cd wixl
  run "$wixl" -o out.msi custom-action-filekey.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi CustomAction
  # Type 3090 is msidbCustomActionTypeExe (18) with deferred
  # (msidbCustomActionTypeInScript, 0x400) and no-impersonate (0x800):
  # Source is a File key, Target the command line
  [ "$(echo "$output" | tr -d '\r' | grep '^RunFile' | cut -f1-4)" = "$(printf 'RunFile\t3090\tFoobarEXE\t/quiet')" ]

  # an undefined FileKey is rejected
  sed "s/FileKey='FoobarEXE'/FileKey='Missing' /" custom-action-filekey.wxs > missing.wxs
  run "$wixl" -o missing.msi missing.wxs
  [ "$status" -ne 0 ]
}

@test "wixl-heat - simple" {
  mkdir -p test/a/b test/c
  touch test/a/file test/c/file
  find test > list
  out=$(cat list | "$wixlheat" -p test/ | grep File | sort)
  [ "$out" = '          <File Id="fil18D0F9984B0565992BE4B64E573B4237" KeyPath="yes" Source="SourceDir/a/file"/>
          <File Id="filD6217F3B9CF0F6E4697D603E4E611F1C" KeyPath="yes" Source="SourceDir/c/file"/>' ]
  out=$(cat list | "$wixlheat" -p test/ -x c | grep File | sort)
  [ "$out" = '          <File Id="fil18D0F9984B0565992BE4B64E573B4237" KeyPath="yes" Source="SourceDir/a/file"/>' ]
}

@test "wixl-heat - trailing separators" {
  mkdir -p test/a testing
  touch test/a/file testing/file

  # the prefix may be given with or without its trailing separator
  out1=$(printf 'test/a/file\n' | "$wixlheat" -p test/ | grep -E '<Directory|<File')
  out2=$(printf 'test/a/file\n' | "$wixlheat" -p test | grep -E '<Directory|<File')
  [ "$out1" = "$out2" ]

  # a directory listed with a trailing separator must not produce an empty
  # Directory name or a doubled separator in the source path
  out=$(printf 'test/a/\ntest/a/file\n' | "$wixlheat" -p test/)
  [[ "$out" != *'Name=""'* ]]
  [[ "$out" != *'Source="SourceDir//'* ]]
  [ "$(echo "$out" | grep -c '<Directory Id=')" -eq 1 ]

  # a sibling that only shares the prefix text is not matched
  out=$(printf 'testing/file\n' | "$wixlheat" -p test)
  [[ "$out" != *'<File'* ]]
}

@test "wixl - XML error" {
  cd wixl

  echo " " > test.wxs
  run "$wixl" test.wxs
  [ "$status" -eq 1 ]
}

@test "wixl - codepage" {
  mkdir -p SourceDir
  echo "hello" > "SourceDir/hello_日本語.txt"
  cat >codepage.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test"
           Language="1033" Codepage="65001"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/hello_日本語.txt" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi codepage.wxs
  [ "$status" -eq 0 ]
  test -f out.msi
  # Windows Installer refuses a Unicode code page in the summary information
  # (msiexec reports 1620), so wixl falls back to an ANSI one there
  echo "$output" | grep -q "codepage 65001 is not supported by Windows Installer"

  run "$msiinfo" suminfo out.msi
  echo "$output" | grep -q "^Codepage: 1252 (4e4)$"

  # the string table keeps the requested code page...
  run "$msiinfo" export out.msi _ForceCodepage
  echo "$output" | grep -q "^65001"

  # ...so the non-ASCII filename is preserved in the MSI
  run "$msiinfo" export out.msi File
  echo "$output" | grep -q "hello_日本語.txt"
}

@test "wixl - ANSI codepage" {
  cd wixl
  run "$wixl" -D Codepage=932 -o out.msi codepage-attr.wxs
  [ "$status" -eq 0 ]

  # an ANSI code page is used for the summary information and the strings
  run "$msiinfo" suminfo out.msi
  echo "$output" | grep -q "^Codepage: 932 (3a4)$"
  run "$msiinfo" export out.msi _ForceCodepage
  echo "$output" | grep -q "^932"
}

@test "wixl - invalid codepage" {
  cd wixl
  run "$wixl" -D Codepage=utf8 -o out.msi codepage-attr.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -q "Product Codepage 'utf8' is not a number"
  [ ! -f out.msi ]
}

@test "wixl - strings not representable in the codepage" {
  cat >cyrillic.wxs <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test"
           Language="1049" Codepage="$(var.Codepage)"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Property Id="GREETING" Value="Hello, мир" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test" />
      </Directory>
    </Directory>
  </Product>
</Wix>
EOF
  run "$wixl" -D Codepage=1251 -o out.msi cyrillic.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Property
  echo "$output" | grep -qF $'GREETING\tHello, мир'

  # the string is not silently saved empty
  run "$wixl" -D Codepage=1252 -o out1252.msi cyrillic.wxs
  [ "$status" -ne 0 ]
  [[ "$output" == *"string \"Hello, мир\" can't be represented in code page 1252"* ]]
  [ ! -f out1252.msi ]
}

@test "wixl - short directory and file names" {
  cd wixl
  mkdir -p SourceDir
  echo "hello" > "SourceDir/long file name.txt"
  cat >shortnames.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALL_ROOT" Name="msi_test 0.1.1">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/long file name.txt" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi shortnames.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi Directory
  [ "$status" -eq 0 ]
  echo "$output" | grep -qF $'INSTALL_ROOT\tProgramFilesFolder\thxcufqx5|msi_test 0.1.1'

  run "$msiinfo" export out.msi File
  [ "$status" -eq 0 ]
  echo "$output" | grep -qF $'F1\tC1\tgzvj5cvr.txt|long file name.txt'
}

@test "wixl - UI ext" {
  cd wixl
  run "$wixl" -o out.msi TestUI.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]
  # FIXME: add tons of tests on out.msi
  test -f out.msi
}

@test "wixl - SetProperty and WixVariable" {
  cd wixl
  mkdir -p SourceDir
  echo "hello" > SourceDir/hello.txt
  cat >setprop.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <WixVariable Id="WixUILicenseRtf" Value="License.rtf" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/hello.txt" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
    <SetProperty Id="ARPINSTALLLOCATION" Value="[INSTALLDIR]" After="CostFinalize" />
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi setprop.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi CustomAction
  [ "$status" -eq 0 ]
  echo "$output" | grep -q $'^SetARPINSTALLLOCATION\t51\tARPINSTALLLOCATION\t\\[INSTALLDIR\\]'

  run "$msiinfo" export out.msi InstallExecuteSequence
  [ "$status" -eq 0 ]
  seqof() { echo "$output" | tr -d '\r' | awk -F '\t' -v a="$1" '$1 == a { print $3 }'; }
  [ "$(seqof SetARPINSTALLLOCATION)" -eq $(( $(seqof CostFinalize) + 1 )) ]
}

@test "wixl - MajorUpgrade schedule and upgrade table" {
  cd wixl
  cat >major.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <MajorUpgrade Schedule="afterInstallInitialize"
                  AllowSameVersionUpgrades="yes"
                  DowngradeErrorMessage="Newer version installed." />
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi major.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi Upgrade
  [ "$status" -eq 0 ]
  upgrade_row() { echo "$output" | tr -d '\r' | awk -F '\t' -v p="$1" '$7 == p { print }'; }
  [ "$(upgrade_row WIX_UPGRADE_DETECTED | cut -f5)" = "513" ]
  [ "$(upgrade_row WIX_DOWNGRADE_DETECTED | cut -f5)" = "2" ]
  [[ "$output" != *WIX_SAME_VERSION_UPGRADE_DETECTED* ]]

  run "$msiinfo" export out.msi InstallExecuteSequence
  [ "$status" -eq 0 ]
  seqof() { echo "$output" | tr -d '\r' | awk -F '\t' -v a="$1" '$1 == a { print $3 }'; }
  [ "$(seqof RemoveExistingProducts)" -eq $(( $(seqof InstallInitialize) + 1 )) ]

  cat >allow.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <MajorUpgrade AllowDowngrades="yes" />
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi allow.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi Upgrade
  [ "$status" -eq 0 ]
  [ "$(upgrade_row WIX_UPGRADE_DETECTED | cut -f2)" = "0" ]
  [ "$(upgrade_row WIX_UPGRADE_DETECTED | cut -f5)" = "257" ]
  [[ "$output" != *WIX_DOWNGRADE_DETECTED* ]]
}

@test "wixl - empty tables are omitted" {
  cd wixl
  cat >empty.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir" />
    <Feature Id="Main" Level="1" />
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi empty.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" tables out.msi
  [ "$status" -eq 0 ]
  for table in Condition CreateFolder DuplicateFile Environment Icon IniFile \
               MsiServiceConfig MoveFile Registry RemoveFile RemoveIniFile \
               ServiceControl ServiceInstall Shortcut; do
    [ -z "$(echo "$output" | grep -x "$table")" ]
  done
  echo "$output" | grep -qx Feature
}

@test "wixl - UIRef enables bundled UI" {
  cd wixl
  cat >uiauto.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Property Id="WIXUI_INSTALLDIR" Value="INSTALL_ROOT" />
    <UIRef Id="WixUI_InstallDir" />
    <UIRef Id="WixUI_ErrorProgressText" />
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi uiauto.wxs --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi Dialog
  [ "$status" -eq 0 ]
  echo "$output" | grep -q $'^InstallDirDlg\t'
  echo "$output" | grep -q $'^BrowseDlg\t'

  run "$msiinfo" export out.msi ControlEvent
  [ "$status" -eq 0 ]
  echo "$output" | tr -d '\r' | grep -q $'^LicenseAgreementDlg\tNext\tNewDialog\tInstallDirDlg\t'

  run "$msiinfo" export out.msi InstallUISequence
  [ "$status" -eq 0 ]
  seqof() { echo "$output" | tr -d '\r' | awk -F '\t' -v a="$1" '$1 == a { print $3 }'; }
  [ "$(seqof MaintenanceWelcomeDlg)" -eq 1296 ]
  [ "$(seqof ResumeDlg)" -eq 1297 ]
  [ "$(seqof WelcomeDlg)" -eq 1298 ]
}

@test "wixl - Publish default Order" {
  cd wixl
  mkdir -p SourceDir
  echo "hello" > SourceDir/hello.txt
  cat >publish.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/hello.txt" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
    <UIRef Id="TestUI" />
  </Product>
  <Fragment>
    <UI Id="TestUI">
      <UIRef Id="WixUI_Minimal" />
      <Dialog Id="TestDlg" Width="370" Height="270" Title="Test">
        <Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Text="Next">
          <Publish Property="A" Value="1" />
          <Publish Property="B" Value="1" />
          <Publish Property="C" Value="1" Order="5" />
          <Publish Property="D" Value="1" />
        </Control>
        <Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Text="Cancel">
          <Publish Event="EndDialog" Value="Exit" />
        </Control>
      </Dialog>
      <Publish Dialog="WelcomeDlg" Control="Next" Event="NewDialog" Value="TestDlg" Order="10" />
      <Publish Dialog="TestDlg" Control="Next" Event="EndDialog" Value="Return" />
    </UI>
  </Fragment>
</Wix>
EOF
  run "$wixl" -o out.msi publish.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi ControlEvent
  [ "$status" -eq 0 ]
  table=$(echo "$output" | tr -d '\r' | tail -n +4)
  echo "$table"
  orderof() { echo "$table" | awk -F '\t' -v d="$1" -v c="$2" -v e="$3" -v a="$4" \
    '$1 == d && $2 == c && $3 == e && $4 == a { print $6 }'; }

  # nested under a Control: one greater than the previous Publish of
  # that control, the next default counts on from an explicit Order
  [ "$(orderof TestDlg Next '[A]' 1)" -eq 1 ]
  [ "$(orderof TestDlg Next '[B]' 1)" -eq 2 ]
  [ "$(orderof TestDlg Next '[C]' 1)" -eq 5 ]
  [ "$(orderof TestDlg Next '[D]' 1)" -eq 6 ]
  [ "$(orderof TestDlg Cancel EndDialog Exit)" -eq 1 ]
  [ "$(orderof WelcomeDlg Next '[WixUI_InstallMode]' Update)" -eq 1 ]
  # under a UI element: always 1, an earlier Order="999" does not leak
  [ "$(orderof ExitDialog Finish EndDialog Return)" -eq 999 ]
  [ "$(orderof VerifyReadyDlg Back NewDialog MaintenanceTypeDlg)" -eq 1 ]
  [ "$(orderof WelcomeDlg Next NewDialog VerifyReadyDlg)" -eq 1 ]
  [ "$(orderof TestDlg Next EndDialog Return)" -eq 1 ]
  # an explicit Order is used as given and runs after the defaults
  [ "$(orderof WelcomeDlg Next NewDialog TestDlg)" -eq 10 ]
}

@test "wixl - Before/After next to standard actions" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/hello.txt
  cat >sequence.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <MajorUpgrade DowngradeErrorMessage="Newer version installed." />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/hello.txt" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
    <CustomAction Id="SetA" Property="A" Value="a" />
    <CustomAction Id="SetB" Property="B" Value="b" />
    <CustomAction Id="SetC" Property="C" Value="c" />
    <CustomAction Id="SetD" Property="D" Value="d" />
    <CustomAction Id="SetE" Property="E" Value="e" />
    <CustomAction Id="SetF" Property="F" Value="f" />
    <CustomAction Id="SetG" Property="G" Value="g" />
    <CustomAction Id="SetH" Property="H" Value="h" />
    <CustomAction Id="SetI" Property="I" Value="i" />
    <CustomAction Id="SetX" Property="X" Value="x" />
    <InstallExecuteSequence>
      <Custom Action="SetA" Before="RemoveFiles" />
      <Custom Action="SetB" After="InstallFiles" />
      <Custom Action="SetC" After="InstallFiles" />
      <Custom Action="SetD" Before="SetE" />
      <Custom Action="SetE" After="WriteRegistryValues" />
      <Custom Action="SetF" Before="InstallFinalize" />
      <Custom Action="SetG" After="SetF" />
      <Custom Action="SetH" Before="LaunchConditions" />
      <Custom Action="SetI" Before="SetG" />
      <Custom Action="SetX" OnExit="success" />
    </InstallExecuteSequence>
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi sequence.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi InstallExecuteSequence
  [ "$status" -eq 0 ]
  table=$(echo "$output" | tr -d '\r' | tail -n +4 | sort -t "$(printf '\t')" -k3,3n)
  order=" $(echo "$table" | cut -f1 | tr '\n' ' ')"
  echo "$order"
  seqof() { echo "$table" | awk -F '\t' -v a="$1" '$1 == a { print $3 }'; }

  # each action sits next to its anchor, not at the start or end of the table
  [[ "$order" == *" InstallValidate RemoveExistingProducts InstallInitialize "* ]]
  [[ "$order" == *" SetA RemoveFiles "* ]]
  [[ "$order" == *" InstallFiles SetB SetC "* ]]
  [[ "$order" == *" WriteRegistryValues SetD SetE "* ]]
  [[ "$order" == *" SetF SetI SetG InstallFinalize "* ]]
  [[ "$order" == *" SetH LaunchConditions "* ]]
  [ "$(seqof RemoveExistingProducts)" -eq 1401 ]
  [ "$(seqof SetB)" -eq 4001 ]
  [ "$(seqof SetC)" -eq 4002 ]
  [ "$(seqof SetA)" -lt "$(seqof RemoveFiles)" ]
  [ "$(seqof SetF)" -lt "$(seqof InstallFinalize)" ]
  [ "$(seqof SetH)" -gt 0 ]
  [ "$(seqof SetX)" -eq -1 ]
}

@test "wixl - external cabinet" {
  mkdir -p SourceDir out
  echo "hello" > SourceDir/hello.txt
  cat >cabinet.wxs <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="$(var.EmbedCab)" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/hello.txt" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF
  run "$wixl" -D EmbedCab=yes -o embedded.msi cabinet.wxs
  [ "$status" -eq 0 ]
  "$msiinfo" extract embedded.msi test.cab > embedded.cab

  # like WiX, a cabinet that isn't embedded is written next to the package
  run "$wixl" -D EmbedCab=no -o out/external.msi cabinet.wxs
  [ "$status" -eq 0 ]
  test -f out/external.msi
  test -f out/test.cab
  [ ! -f test.cab ]
  cmp embedded.cab out/test.cab
  run "$msiinfo" export out/external.msi Media
  echo "$output" | grep -qF $'\ttest.cab\t'
  run "$msiinfo" streams out/external.msi
  [[ "$output" != *"test.cab"* ]]

  # the default output path has no directory component
  run "$wixl" -D EmbedCab=no -o external.msi cabinet.wxs
  [ "$status" -eq 0 ]
  test -f external.msi
  test -f test.cab
  cmp out/test.cab test.cab
}

@test "wixl - external cabinet name" {
  cd wixl

  sed -e "s/Cabinet='Sample.cab'/Cabinet='..\\/evil.cab'/" \
      -e "s/EmbedCab='yes'/EmbedCab='no'/" SampleFirst.wxs > evil.wxs
  run "$wixl" -o evil.msi evil.wxs
  [ "$status" -eq 1 ]
  [[ "$output" == *"Invalid cabinet name"* ]]
  [ ! -f evil.cab ]
  [ ! -f ../evil.cab ]

  sed -e "s/Cabinet='Sample.cab'/Cabinet='evil.msi'/" \
      -e "s/EmbedCab='yes'/EmbedCab='no'/" SampleFirst.wxs > overwrite.wxs
  run "$wixl" -o evil.msi overwrite.wxs
  [ "$status" -eq 1 ]
  [[ "$output" == *"would overwrite the package"* ]]
}

@test "wixl - reproducible build with SOURCE_DATE_EPOCH" {
  cd wixl
  sed "s/<Package Id='\*'/<Package Id='11111111-2222-3333-4444-555555555555'/" SampleFirst.wxs > repro.wxs
  export SOURCE_DATE_EPOCH=1700000000
  run "$wixl" -o out1.msi repro.wxs
  [ "$status" -eq 0 ]
  # input files newer than SOURCE_DATE_EPOCH are clamped in the cabinet
  touch -t 203001010000 FoobarAppl10.exe Manual.pdf Helper.dll
  sleep 1
  run "$wixl" -o out2.msi repro.wxs
  [ "$status" -eq 0 ]
  cmp out1.msi out2.msi

  run "$msiinfo" suminfo out1.msi
  echo "$output" | grep -F "{11111111-2222-3333-4444-555555555555}"
  unset SOURCE_DATE_EPOCH
}

@test "wixl - invalid Package Id" {
  cd wixl
  for id in '{11111111-2222-3333-4444-555555555555' '11111111-2222-3333-4444-555555555555}'; do
    sed "s/<Package Id='\*'/<Package Id='$id'/" SampleFirst.wxs > invalid.wxs
    run "$wixl" -o out.msi invalid.wxs
    [ "$status" -ne 0 ]
    echo "$output" | grep -F "invalid Package Id: $id"
  done
}

@test "wixl - environment ids" {
  cd wixl
  cat >environment.wxs <<EOF
<?xml version='1.0' encoding='windows-1252'?>
<Wix xmlns='http://schemas.microsoft.com/wix/2006/wi'>
  <Product Name='Env test' Id='ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE' UpgradeCode='ABCDDCBA-7349-453F-94F6-BCB5110BA4FD'
    Language='1033' Codepage='1252' Version='1.0.0' Manufacturer='Test'>
    <Package Id='*' Keywords='Installer' Description='Env test' Manufacturer='Test'
      InstallerVersion='100' Languages='1033' Compressed='yes' SummaryCodepage='1252' />
    <Directory Id='TARGETDIR' Name='SourceDir'>
      <Directory Id='INSTALLDIR' Name='EnvTest'>
        <Component Id='EnvComponent' Guid='ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471'>
          <Environment Name='FOO' Value='a' Action='set' Part='all' Permanent='no' System='no' />
          <Environment Name='FOO' Value='b' Action='set' Part='all' Permanent='no' System='yes' />
          <Environment Id='ExplicitEnv' Name='BAR' Value='c' Action='set' Part='all' Permanent='no' System='no' />
          <RegistryValue Root='HKCU' Key='Software\EnvTest' Type='string' Value='' KeyPath='yes' />
        </Component>
      </Directory>
    </Directory>
    <Feature Id='Complete' Level='1'>
      <ComponentRef Id='EnvComponent' />
    </Feature>
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi environment.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export -s out.msi Environment
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | grep -c '^INSERT INTO')" -eq 3 ]
  echo "$output" | grep -F "'ExplicitEnv'"
  ids=$(echo "$output" | sed -n "s/^INSERT INTO .* VALUES ('\([^']*\)'.*/\1/p" | sort -u)
  [ "$(echo "$ids" | wc -l)" -eq 3 ]
}

@test "wixl - Environment Permanent controls remove-on-uninstall" {
  cd wixl
  cat >environment-permanent.wxs <<EOF
<?xml version='1.0' encoding='windows-1252'?>
<Wix xmlns='http://schemas.microsoft.com/wix/2006/wi'>
  <Product Name='Env test' Id='ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE' UpgradeCode='ABCDDCBA-7349-453F-94F6-BCB5110BA4FD'
    Language='1033' Codepage='1252' Version='1.0.0' Manufacturer='Test'>
    <Package Id='*' Keywords='Installer' Description='Env test' Manufacturer='Test'
      InstallerVersion='100' Languages='1033' Compressed='yes' SummaryCodepage='1252' />
    <Directory Id='TARGETDIR' Name='SourceDir'>
      <Directory Id='INSTALLDIR' Name='EnvTest'>
        <Component Id='EnvComponent' Guid='ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471'>
          <Environment Name='DEFAULT_REMOVE' Value='a' Action='set' Part='all' />
          <Environment Name='EXPLICIT_REMOVE' Value='b' Action='set' Part='all' Permanent='no' />
          <Environment Name='EXPLICIT_KEEP' Value='c' Action='set' Part='all' Permanent='yes' />
          <Environment Name='SYSTEM_KEEP' Value='d' Action='set' Part='all' Permanent='yes' System='yes' />
          <RegistryValue Root='HKCU' Key='Software\EnvTest' Type='string' Value='' KeyPath='yes' />
        </Component>
      </Directory>
    </Directory>
    <Feature Id='Complete' Level='1'>
      <ComponentRef Id='EnvComponent' />
    </Feature>
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi environment-permanent.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export -s out.msi Environment
  [ "$status" -eq 0 ]
  # Permanent="no" is the default and removes the variable on uninstall
  echo "$output" | grep -F "'=-DEFAULT_REMOVE'"
  echo "$output" | grep -F "'=-EXPLICIT_REMOVE'"
  # Permanent="yes" keeps the variable on uninstall
  echo "$output" | grep -F "'=EXPLICIT_KEEP'"
  echo "$output" | grep -F "'=*SYSTEM_KEEP'"
}

@test "wixl-heat - reproducible directory ids" {
  mkdir -p test/a/b test/c
  touch test/a/file test/a/b/file test/c/file
  # test/a is listed again after test/c
  printf '%s\n' test/a/file test/c/file test/a/b/file > list
  out1=$("$wixlheat" -p test/ < list)
  out2=$("$wixlheat" -p test/ < list)
  [ "$out1" = "$out2" ]
  ids=$(echo "$out1" | grep -o 'Directory Id="[^"]*"' | sort)
  [ "$(echo "$ids" | wc -l)" -eq 4 ]
  [ "$(echo "$ids" | uniq | wc -l)" -eq 4 ]
  # fragments for other component groups don't share directory ids
  out3=$("$wixlheat" -p test/ --component-group CG.other < list)
  ids3=$(echo "$out3" | grep -o 'Directory Id="[^"]*"' | sort)
  [ -z "$(comm -12 <(echo "$ids") <(echo "$ids3"))" ]
  # fragments harvested from different source roots don't share directory ids
  mkdir -p other/a
  touch other/a/file
  out4=$(printf '%s\n' other/a/file | "$wixlheat" -p other/)
  ids4=$(echo "$out4" | grep -o 'Directory Id="[^"]*"' | sort)
  [ -z "$(comm -12 <(echo "$ids") <(echo "$ids4"))" ]
}

@test "wixl-heat - output builds without preprocessor warnings" {
  mkdir -p SourceDir/a
  echo "hello" > SourceDir/a/file
  printf '%s\n' SourceDir/a/file | "$wixlheat" -p SourceDir/ \
    --component-group CG --directory-ref INSTALLDIR > heat.wxs
  # wixl-heat records how the fragment was generated in <?ignore?>
  grep -qF '<?ignore' heat.wxs
  cat >heat-product.wxs <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test" />
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentGroupRef Id="CG" />
    </Feature>
  </Product>
</Wix>
EOF
  run "$wixl" -o out.msi heat-product.wxs heat.wxs
  [ "$status" -eq 0 ]
  [[ "$output" != *"unhandled preprocessor instruction"* ]]
  test -f out.msi

  run "$wixl" -E heat.wxs
  [ "$status" -eq 0 ]
  [[ "$output" != *"unhandled preprocessor instruction"* ]]
  [[ "$output" != *"<?ignore"* ]]
}

@test "wixl - File DefaultVersion and DefaultLanguage" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/app.exe
  echo "hello" > SourceDir/readme.txt
  cat >version.wxs <<EOF2
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/app.exe" KeyPath="yes"
                  DefaultVersion="1.2.3.4" DefaultLanguage="1033" />
          </Component>
          <Component Id="C2" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD472">
            <File Id="F2" Source="SourceDir/readme.txt" KeyPath="yes"
                  DefaultLanguage="0" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Complete" Level="1">
      <ComponentRef Id="C1" />
      <ComponentRef Id="C2" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi version.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi File
  [ "$status" -eq 0 ]
  table=$(echo "$output" | tr -d '\r')
  echo "$table"
  col() { echo "$table" | awk -F '\t' -v f="$1" -v c="$2" '$1 == f { print $c }'; }
  [ "$(col F1 5)" = "1.2.3.4" ]
  [ "$(col F1 6)" = "1033" ]
  [ "$(col F2 5)" = "" ]
  [ "$(col F2 6)" = "0" ]
  [ "$(col F1 7)" -eq 512 ]
  [ "$(col F1 8)" -ge 1 ]
  [ "$(col F2 8)" -ge 1 ]

  # versioned files must not get a hash row; unversioned files still need one
  run "$msiinfo" export out.msi MsiFileHash
  [ "$status" -eq 0 ]
  hashes=$(echo "$output" | tr -d '\r')
  echo "$hashes"
  hashof() { echo "$hashes" | awk -F '\t' -v f="$1" '$1 == f { print $1 }'; }
  [ -z "$(hashof F1)" ]
  [ "$(hashof F2)" = "F2" ]

  for bad in en-US 1033abc 65536 -1; do
    sed "s/DefaultLanguage=\"1033\"/DefaultLanguage=\"$bad\"/" version.wxs > invalid.wxs
    run "$wixl" -o invalid.msi invalid.wxs
    [ "$status" -eq 1 ]
    echo "$output" | grep -q "invalid DefaultLanguage"
  done
}

@test "wixl - file version from PE version resource" {
  mkdir -p SourceDir
  cp wixl/Versioned.dll SourceDir/
  echo "hello" > SourceDir/conf.ini
  echo "hello" > SourceDir/readme.txt
  cat >version.wxs <<EOF2
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="Dll" Source="SourceDir/Versioned.dll" KeyPath="yes"
                  DefaultVersion="9.9.9.9" DefaultLanguage="1031" />
          </Component>
          <Component Id="C2" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD472">
            <File Id="Conf" Source="SourceDir/conf.ini" KeyPath="yes"
                  DefaultVersion="2.0.0.0" DefaultLanguage="1033" />
          </Component>
          <Component Id="C3" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD473">
            <File Id="Readme" Source="SourceDir/readme.txt" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
      <ComponentRef Id="C2" />
      <ComponentRef Id="C3" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi version.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi File
  [ "$status" -eq 0 ]
  echo "$output"
  field() { echo "$output" | awk -F '\t' -v f="$1" -v c="$2" '$1 == f { print $c }'; }
  # the version resource wins over DefaultVersion/DefaultLanguage
  [ "$(field Dll 5)" = "1.2.3.4" ]
  [ "$(field Dll 6)" = "1033" ]
  [ "$(field Conf 5)" = "2.0.0.0" ]
  [ "$(field Conf 6)" = "1033" ]
  [ "$(field Readme 5)" = "" ]
  [ "$(field Readme 6)" = "" ]

  # only unversioned files get a hash
  run "$msiinfo" export out.msi MsiFileHash
  [ "$status" -eq 0 ]
  hashes=$(echo "$output" | tail -n +4 | cut -f1)
  [ "$hashes" = "Readme" ]
}

@test "wixl - unsupported attributes and elements" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/hello.txt
  cat >unsupported.wxs <<EOF2
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi"
     xmlns:util="http://schemas.microsoft.com/wix/UtilExtension">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012" xml:lang="en">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471" util:Guid="nope" util:Bogus="1">
            <File Id="F1" Source="SourceDir/hello.txt" KeyPath="yes" Bogus="yes" />
            @CHILD@
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF2
  # an unsupported attribute is ignored with a warning
  sed 's/@CHILD@//' unsupported.wxs > attr.wxs
  run "$wixl" -o out.msi attr.wxs
  [ "$status" -eq 0 ]
  echo "$output" | grep -F "File F1: unsupported attribute Bogus, ignored"
  # an extension attribute doesn't override wixl's attribute of the same name
  echo "$output" | grep -F "Component C1: unsupported attribute util:Guid, ignored"
  echo "$output" | grep -F "Component C1: unsupported attribute util:Bogus, ignored"
  [[ "$output" != *"xml:lang"* ]]
  run "$msiinfo" export out.msi Component
  [ "$status" -eq 0 ]
  echo "$output" | grep -F "{ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471}"

  # an unsupported element is an error, not a crash
  sed 's/@CHILD@/<Bogus \/>/' unsupported.wxs > elem.wxs
  run "$wixl" -o out.msi elem.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "Component C1: unsupported element Bogus"

  # a foreign element with a known name is not a WiX element
  sed 's|@CHILD@|<util:File Id="F2" Source="SourceDir/hello.txt" KeyPath="yes" />|' \
      unsupported.wxs > ns-elem.wxs
  run "$wixl" -o out.msi ns-elem.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "Component C1: unsupported element util:File"
}

@test "wixl - RegistryValue type is case-insensitive" {
  cat >registry-type.wxs <<'EOF2'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
        <RegistryValue Root="HKLM" Key="Software\Test" Name="v"
                       Type="multiString" Value="a" KeyPath="yes" />
      </Component>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi registry-type.wxs
  [ "$status" -eq 0 ]

  sed 's/Type="multiString"/Type="bogus"/' registry-type.wxs > bad-type.wxs
  run "$wixl" -o out.msi bad-type.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "Can't convert string 'bogus' to enum"
}

@test "wixl - MultiStringValue registry values" {
  cat >multistring.wxs <<'EOF2'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
        <RegistryValue Id="R1" Root="HKLM" Key="Software\Test" Name="v1"
                       Type="multiString" KeyPath="yes">
          <MultiStringValue Value="a" />
          <MultiStringValue Value="b" />
        </RegistryValue>
        <RegistryValue Id="R2" Root="HKLM" Key="Software\Test" Name="v2"
                       Type="multiString" Action="append">
          <MultiStringValue>c</MultiStringValue>
          <MultiStringValue>d</MultiStringValue>
        </RegistryValue>
        <RegistryValue Id="R3" Root="HKLM" Key="Software\Test" Name="v3"
                       Type="multiString" Action="Prepend">
          <MultiStringValue>e</MultiStringValue>
        </RegistryValue>
        <RegistryValue Id="R4" Root="HKLM" Key="Software\Test" Name="v4"
                       Type="multiString">
          <MultiStringValue>f</MultiStringValue>
        </RegistryValue>
        <RegistryValue Id="R5" Root="HKLM" Key="Software\Test" Name="v5"
                       Type="multiString" Action="append" Value="g" />
      </Component>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi multistring.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi Registry
  [ "$status" -eq 0 ]
  registry=$(echo "$output" | tr -d '\r')
  value() { echo "$registry" | awk -F '\t' -v r="$1" '$1 == r { print $5 }'; }
  [ "$(value R1)" = "a[~]b" ]
  [ "$(value R2)" = "[~]c[~]d" ]
  [ "$(value R3)" = "e[~]" ]
  [ "$(value R4)" = "f" ]
  [ "$(value R5)" = "[~]g" ]

  sed 's/Action="append"/Action="bogus"/' multistring.wxs > bad-action.wxs
  run "$wixl" -o out.msi bad-action.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "invalid Action 'bogus'"

  sed 's/Type="multiString" Action="append" Value="g"/Type="string" Action="append" Value="g"/' \
      multistring.wxs > bad-type.wxs
  run "$wixl" -o out.msi bad-type.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "Action 'append' requires type multiString"

  sed 's/Id="R1" Root="HKLM"/Id="R1" Value="x" Root="HKLM"/' \
      multistring.wxs > bad-value.wxs
  run "$wixl" -o out.msi bad-value.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "Value cannot be combined with MultiStringValue"

  sed 's/Type="multiString" KeyPath="yes"/Type="string" KeyPath="yes"/' \
      multistring.wxs > bad-child-type.wxs
  run "$wixl" -o out.msi bad-child-type.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "MultiStringValue requires type multiString"
}

@test "wixl - ServiceConfig" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/svc.exe
  cat >serviceconfig.wxs <<EOF2
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="500" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/svc.exe" KeyPath="yes" />
            <ServiceInstall Id="S1" Name="my-svc" Type="ownProcess" Start="auto" ErrorControl="normal">
              <ServiceConfig DelayedAutoStart="yes" FailureActionsWhen="failedToStopOrReturnedError"
                             OnInstall="yes" OnReinstall="yes" />
            </ServiceInstall>
            <ServiceConfig Id="Other" ServiceName="other-svc" PreShutdownDelay="60000"
                           ServiceSid="restricted" OnUninstall="yes" />
            <ServiceConfig Id="Zeros" ServiceName="zeros-svc" DelayedAutoStart="no"
                           FailureActionsWhen="failedToStop" ServiceSid="none" OnInstall="yes" />
            <ServiceConfig Id="Prop" ServiceName="prop-svc" PreShutdownDelay="[DELAY]"
                           OnReinstall="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi serviceconfig.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi MsiServiceConfig
  [ "$status" -eq 0 ]
  rows=$(echo "$output" | tr -d '\r' | tail -n +4 | LC_ALL=C sort)
  [ "$rows" = "$(printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
      Other.PD other-svc 2 7 60000 C1 \
      Other.SS other-svc 2 5 3 C1 \
      Prop.PD prop-svc 4 7 [DELAY] C1 \
      Zeros.DS zeros-svc 1 3 0 C1 \
      Zeros.FA zeros-svc 1 4 0 C1 \
      Zeros.SS zeros-svc 1 5 0 C1 \
      my_svc.DS my-svc 5 3 1 C1 \
      my_svc.FA my-svc 5 4 1 C1)" ]

  run "$msiinfo" export out.msi InstallExecuteSequence
  [ "$status" -eq 0 ]
  echo "$output" | tr -d '\r' | grep -q "$(printf 'MsiConfigureServices\tVersionNT>=600\t5850')"

  # WiX requires an event and a setting
  sed 's/ OnUninstall="yes"//' serviceconfig.wxs > noevent.wxs
  run "$wixl" -o out.msi noevent.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "OnInstall, OnReinstall or OnUninstall is required"

  # an invalid yes/no value is an error, not silently treated as no
  sed 's/OnUninstall="yes"/OnUninstall="maybe"/' serviceconfig.wxs > badyesno.wxs
  run "$wixl" -o out.msi badyesno.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "OnUninstall must be yes or no, not 'maybe'"

  # the same setting twice for one service needs distinct ids
  sed 's/Id="Other" ServiceName="other-svc" PreShutdownDelay="60000"/ServiceName="my-svc" DelayedAutoStart="no"/' serviceconfig.wxs > dup.wxs
  run "$wixl" -o out.msi dup.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "duplicate MsiServiceConfig row my_svc.DS"

  # ids are made from the name like WiX does
  sed 's/Id="Other" ServiceName="other-svc"/ServiceName="1a..b"/' serviceconfig.wxs > name.wxs
  run "$wixl" -o out.msi name.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi MsiServiceConfig
  echo "$output" | tr -d '\r' | grep -q "^_1a_b\.PD"
}

@test "wixl - util:ServiceConfig" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/svc.exe
  cat >utilsc.wxs <<'EOF2'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi"
     xmlns:util="http://schemas.microsoft.com/wix/UtilExtension">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/svc.exe" KeyPath="yes" />
            <ServiceInstall Id="S1" Name="my svc" Type="ownProcess" Start="auto" ErrorControl="normal">
              <util:ServiceConfig FirstFailureActionType="restart" SecondFailureActionType="restart"
                                  ThirdFailureActionType="none" ResetPeriodInDays="1"
                                  RestartServiceDelayInSeconds="60" />
            </ServiceInstall>
            <util:ServiceConfig ServiceName="other" FirstFailureActionType="runCommand"
                                SecondFailureActionType="reboot" ThirdFailureActionType="restart"
                                ProgramCommandLine='"[INSTALLDIR]svc.exe" --recover' RebootMessage="bye [x]" />
            <util:ServiceConfig ServiceName="other" FirstFailureActionType="restart"
                                ProgramCommandLine="[INSTALLDIR]" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi utilsc.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi CustomAction
  [ "$status" -eq 0 ]
  ca=$(echo "$output" | tr -d '\r')
  # 3122 = exe from property (50), deferred, no impersonation
  echo "$ca" | grep -qxF "$(printf 'UtilServiceConfig_my_svc\t3122\tWixlScExe\tfailure "my svc" reset= 86400 actions= restart/60000/restart/60000\t')"
  echo "$ca" | grep -qxF "$(printf 'UtilServiceConfig_other\t3122\tWixlScExe\tfailure "other" reset= 0 actions= run/0/reboot/0/restart/0 command= "\\"[INSTALLDIR]svc.exe\\" --recover" reboot= "bye [\\[]x[\\]]"\t')"
  # a value ending with a property gets a space, so a trailing backslash can't escape the quote
  echo "$ca" | grep -qxF "$(printf 'UtilServiceConfig_other_2\t3122\tWixlScExe\tfailure "other" reset= 0 actions= restart/0 command= "[INSTALLDIR] "\t')"
  echo "$ca" | grep -qxF "$(printf 'WixlSetScExe\t51\tWixlScExe\t[SystemFolder]sc.exe\t')"

  run "$msiinfo" export out.msi InstallExecuteSequence
  [ "$status" -eq 0 ]
  seq=$(echo "$output" | tr -d '\r')
  seqof() { echo "$seq" | awk -F '\t' -v a="$1" '$1 == a { print $3 }'; }
  condof() { echo "$seq" | awk -F '\t' -v a="$1" '$1 == a { print $2 }'; }
  [ "$(condof UtilServiceConfig_my_svc)" = '$C1>2' ]
  # the default condition of InstallServices is kept
  [ "$(condof InstallServices)" = 'VersionNT' ]
  [ "$(seqof UtilServiceConfig_my_svc)" -gt "$(seqof InstallServices)" ]
  [ "$(seqof UtilServiceConfig_my_svc)" -lt "$(seqof InstallFinalize)" ]
  [ "$(seqof WixlSetScExe)" -gt "$(seqof CostFinalize)" ]
  [ "$(seqof WixlSetScExe)" -lt "$(seqof InstallInitialize)" ]

  # one action per util:ServiceConfig
  [ "$(echo "$ca" | grep -c '^UtilServiceConfig_')" -eq 3 ]

  # a none action between two others can't be expressed for sc.exe
  sed 's/ThirdFailureActionType="none"/ThirdFailureActionType="restart"/; s/SecondFailureActionType="restart"/SecondFailureActionType="none"/' utilsc.wxs > gap.wxs
  run "$wixl" -o out.msi gap.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "a none failure action before another action is not supported"

  # numbers must fit sc.exe's milliseconds
  sed 's/RestartServiceDelayInSeconds="60"/RestartServiceDelayInSeconds="3000000"/' utilsc.wxs > big.wxs
  run "$wixl" -o out.msi big.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "invalid RestartServiceDelayInSeconds 3000000"

  # WiX's custom action compares the failure action types case-insensitively
  sed 's/FirstFailureActionType="restart"/FirstFailureActionType="Restart"/' utilsc.wxs > case.wxs
  run "$wixl" -o out.msi case.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi CustomAction
  echo "$output" | tr -d '\r' | grep -qF 'actions= restart/60000/restart/60000'

  # an unknown failure action type is still an error
  sed 's/FirstFailureActionType="restart"/FirstFailureActionType="bogus"/' utilsc.wxs > badtype.wxs
  run "$wixl" -o out.msi badtype.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "invalid failure action type bogus"
}

@test "wixl - util:ServiceConfig without ServiceInstall" {
  cat >utilsc2.wxs <<'EOF2'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi"
     xmlns:util="http://schemas.microsoft.com/wix/UtilExtension">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Property Id="SVCNAME" Value="Spooler" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
        <RegistryValue Root="HKLM" Key="Software\Test" Name="v" Value="1" Type="string" KeyPath="yes" />
        <util:ServiceConfig ServiceName="[SVCNAME]" FirstFailureActionType="runCommand"
                            ProgramCommandLine='C:\a b\run.exe "C:\dir\\"' />
      </Component>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi utilsc2.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi CustomAction
  [ "$status" -eq 0 ]
  ca=$(echo "$output" | tr -d '\r')
  # no space after the formatted service name, and the backslashes before
  # a quote and at the end are doubled
  echo "$ca" | grep -F 'failure "[SVCNAME]" reset= 0 actions= run/0 command= "C:\a b\run.exe \"C:\dir\\\\\""'

  # inside the install script, without adding InstallFiles or InstallServices
  run "$msiinfo" export out.msi InstallExecuteSequence
  [ "$status" -eq 0 ]
  seq=$(echo "$output" | tr -d '\r')
  seqof() { echo "$seq" | awk -F '\t' -v a="$1" '$1 == a { print $3 }'; }
  [ "$(seqof UtilServiceConfig__SVCNAME_)" -gt "$(seqof InstallInitialize)" ]
  [ "$(seqof UtilServiceConfig__SVCNAME_)" -lt "$(seqof InstallFinalize)" ]
  [ -z "$(seqof InstallFiles)" ]
  [ -z "$(seqof InstallServices)" ]
}
@test "wixl - fw:FirewallException" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/app.exe
  cat >fw.wxs <<'EOF2'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi"
     xmlns:fw="http://schemas.microsoft.com/wix/FirewallExtension">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/app.exe" KeyPath="yes">
              <fw:FirewallException Id="App" Name="My App" Scope="localSubnet" Profile="private"
                                    fw:Description="a \ b [x]" xml:lang="en" />
            </File>
          </Component>
          <Component Id="C2" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD472">
            <CreateFolder />
            <fw:FirewallException Id="Port" Name="[ProductName] port" Port="[LISTEN_PORT]" IgnoreFailure="yes">
              <fw:RemoteAddress>10.0.0.0/8</fw:RemoteAddress>
              <fw:RemoteAddress>LocalSubnet</fw:RemoteAddress>
              <fw:RemoteAddress>*</fw:RemoteAddress>
            </fw:FirewallException>
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
      <ComponentRef Id="C2" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi fw.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi CustomAction
  [ "$status" -eq 0 ]
  ca=$(echo "$output" | tr -d '\r')
  row() { printf '%s\t%s\tWixlNetshExe\t%s\t' "$1" "$2" "$3"; }
  # 3122 = exe from property (50), deferred, no impersonation; +64 ignore
  # the exit code; +256 rollback
  del='advfirewall firewall delete rule name="My App" dir=in'
  add='advfirewall firewall add rule name="My App" dir=in program="[#F1]" action=allow enable=yes profile=private remoteip="localsubnet" edge=yes description="a \ b [\[]x[\]]"'
  echo "$ca" | grep -qxF "$(row Fw_App.RestoreRollback 3442 "$add")"
  echo "$ca" | grep -qxF "$(row Fw_App.RemoveBeforeAdd 3186 "$del")"
  echo "$ca" | grep -qxF "$(row Fw_App.AddRollback 3442 "$del")"
  echo "$ca" | grep -qxF "$(row Fw_App.Add 3122 "$add")"
  echo "$ca" | grep -qxF "$(row Fw_App.RemoveRollback 3442 "$add")"
  echo "$ca" | grep -qxF "$(row Fw_App.Remove 3186 "$del")"
  # a port rule, TCP by default, with IgnoreFailure
  echo "$ca" | grep -qxF "$(row Fw_Port.Add 3186 'advfirewall firewall add rule name="[ProductName] port" dir=in protocol=tcp localport="[LISTEN_PORT]" action=allow enable=yes profile=any remoteip="any"')"
  # without *, the remote addresses are passed as a list
  sed '/<fw:RemoteAddress>\*<\/fw:RemoteAddress>/d' fw.wxs > noany.wxs
  run "$wixl" -o out.msi noany.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi CustomAction
  echo "$output" | tr -d '\r' | grep -qF 'remoteip="10.0.0.0/8,LocalSubnet"'
  # a port from a property may differ when the rule is removed, so
  # deleting doesn't use it
  echo "$ca" | grep -qxF "$(row Fw_Port.Remove 3186 'advfirewall firewall delete rule name="[ProductName] port" dir=in')"
  echo "$ca" | grep -qxF "$(printf 'WixlSetNetshExe\t51\tWixlNetshExe\t[SystemFolder]netsh.exe\t')"
  [ "$(echo "$ca" | grep -c '^Fw_')" -eq 12 ]

  run "$msiinfo" export out.msi InstallExecuteSequence
  [ "$status" -eq 0 ]
  seq=$(echo "$output" | tr -d '\r')
  seqof() { echo "$seq" | awk -F '\t' -v a="$1" '$1 == a { print $3 }'; }
  condof() { echo "$seq" | awk -F '\t' -v a="$1" '$1 == a { print $2 }'; }
  [ "$(condof Fw_App.Add)" = '$C1>2' ]
  [ "$(condof Fw_App.Remove)" = '$C1=2' ]
  [ "$(condof Fw_App.RestoreRollback)" = '$C1>2 AND ?C1>2' ]
  [ "$(condof Fw_Port.Add)" = '$C2>2' ]
  [ "$(seqof Fw_App.RestoreRollback)" -gt "$(seqof InstallFiles)" ]
  [ "$(seqof Fw_App.RemoveBeforeAdd)" -gt "$(seqof Fw_App.RestoreRollback)" ]
  [ "$(seqof Fw_App.AddRollback)" -gt "$(seqof Fw_App.RemoveBeforeAdd)" ]
  [ "$(seqof Fw_App.Add)" -gt "$(seqof Fw_App.AddRollback)" ]
  # all rules are deleted before any is added, as they may share a name
  [ "$(seqof Fw_App.AddRollback)" -gt "$(seqof Fw_Port.RemoveBeforeAdd)" ]
  [ "$(seqof Fw_Port.AddRollback)" -gt "$(seqof Fw_App.RemoveBeforeAdd)" ]
  [ "$(seqof Fw_App.Add)" -lt "$(seqof InstallFinalize)" ]
  [ "$(seqof Fw_App.RemoveRollback)" -gt "$(seqof InstallInitialize)" ]
  [ "$(seqof Fw_App.Remove)" -gt "$(seqof Fw_App.RemoveRollback)" ]
  [ "$(seqof Fw_App.Remove)" -lt "$(seqof RemoveFiles)" ]
  [ "$(seqof WixlSetNetshExe)" -gt "$(seqof CostFinalize)" ]
  [ "$(seqof WixlSetNetshExe)" -lt "$(seqof InstallInitialize)" ]

  # the native netsh.exe for 64-bit packages
  run "$wixl" -a x64 -o out64.msi fw.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out64.msi CustomAction
  [ "$status" -eq 0 ]
  echo "$output" | tr -d '\r' | grep -qxF "$(printf 'WixlSetNetshExe\t51\tWixlNetshExe\t[System64Folder]netsh.exe\t')"

  # errors like WiX's
  sed 's/ Scope="localSubnet"//' fw.wxs > noscope.wxs
  run "$wixl" -o out.msi noscope.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "FirewallException App: Scope or RemoteAddress is required"
  sed 's/ IgnoreFailure="yes"/ IgnoreFailure="yes" Scope="any"/' fw.wxs > both.wxs
  run "$wixl" -o out.msi both.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "FirewallException Port: Scope and RemoteAddress can't be used together"
  sed 's#<fw:RemoteAddress>\*</fw:RemoteAddress>#<fw:RemoteAddress> </fw:RemoteAddress>#' fw.wxs > empty.wxs
  run "$wixl" -o out.msi empty.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "FirewallException Port: empty RemoteAddress"
  sed 's/ Profile="private"/ Profile="private" Direction="out"/' fw.wxs > v4.wxs
  run "$wixl" -o out.msi v4.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "FirewallException App: unsupported attribute Direction"

  # like WiX, a rule with a program is also restricted to its Port and
  # Protocol
  sed 's/Id="App" Name="My App"/Id="App" Name="My App" Port="8080" Protocol="udp"/' fw.wxs > pport.wxs
  run "$wixl" -o out.msi pport.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi CustomAction
  [ "$status" -eq 0 ]
  ca=$(echo "$output" | tr -d '\r')
  addrow=$(echo "$ca" | awk -F '\t' '$1 == "Fw_App.Add" { print $4 }')
  [[ "$addrow" == *' program="[#F1]" protocol=udp localport="8080" '* ]]
  [[ "$addrow" == *' edge=yes'* ]]

  # a longer name than the CustomAction.Target column can hold gives a warning
  long=$(printf 'x%.0s' {1..240})
  sed "s/Name=\"My App\"/Name=\"$long\"/" fw.wxs > long.wxs
  run "$wixl" -o out.msi long.wxs
  [ "$status" -eq 0 ]
  echo "$output" | grep -F "FirewallException App: the netsh command line is longer than 255 characters"

  # Ids must be valid identifiers, as in WiX
  sed 's/Id="App"/Id="A B"/' fw.wxs > badid.wxs
  run "$wixl" -o out.msi badid.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "FirewallException A B: invalid Id"

  # duplicate Ids would produce duplicate action names
  sed 's/Id="Port"/Id="App"/' fw.wxs > dupid.wxs
  run "$wixl" -o out.msi dupid.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "FirewallException App: duplicate Id"
}
@test "wixl - util:EventSource" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/app.exe
  cat >eventsource.wxs <<'EOF2'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi"
     xmlns:util="http://schemas.microsoft.com/wix/UtilExtension">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" InstallScope="perMachine" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="App" Source="SourceDir/app.exe" KeyPath="yes" />
            <util:EventSource Log="Application" Name="app"
                              EventMessageFile="%SystemRoot%\System32\EventCreate.exe"
                              SupportsErrors="yes" SupportsInformationals="yes"
                              SupportsWarnings="yes" />
          </Component>
          <Component Id="C2" Guid="*">
            <util:EventSource Log="Custom" Name="other" KeyPath="yes"
                              EventMessageFile="[INSTALLDIR]msg.dll"
                              CategoryMessageFile="[INSTALLDIR]cat.dll" CategoryCount="3"
                              ParameterMessageFile="[INSTALLDIR]param.dll"
                              SupportsSuccessAudits="yes" SupportsFailureAudits="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
      <ComponentRef Id="C2" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi eventsource.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi Registry
  [ "$status" -eq 0 ]
  regs=$(echo "$output" | tail -n +4 | cut -f2- | tr -d '\r' | sort)
  exp=$(sort <<'EOF2'
2	SYSTEM\CurrentControlSet\Services\EventLog\Application\app	EventMessageFile	#%%SystemRoot%\System32\EventCreate.exe	C1
2	SYSTEM\CurrentControlSet\Services\EventLog\Application\app	TypesSupported	#7	C1
2	SYSTEM\CurrentControlSet\Services\EventLog\Custom\other	EventMessageFile	#%[INSTALLDIR]msg.dll	C2
2	SYSTEM\CurrentControlSet\Services\EventLog\Custom\other	CategoryMessageFile	#%[INSTALLDIR]cat.dll	C2
2	SYSTEM\CurrentControlSet\Services\EventLog\Custom\other	CategoryCount	#3	C2
2	SYSTEM\CurrentControlSet\Services\EventLog\Custom\other	ParameterMessageFile	#%[INSTALLDIR]param.dll	C2
2	SYSTEM\CurrentControlSet\Services\EventLog\Custom\other	TypesSupported	#24	C2
EOF2
)
  [ "$regs" = "$exp" ]

  # KeyPath="yes" makes the EventMessageFile value the key path
  run "$msiinfo" export out.msi Component
  [ "$status" -eq 0 ]
  c2=$(echo "$output" | awk -F '\t' '$1 == "C2" { print $6 }' | tr -d '\r')
  # msidbComponentAttributesRegistryKeyPath
  [ "$(echo "$output" | awk -F '\t' '$1 == "C2" { print $4 }')" = "4" ]
  # without KeyPath the EventSource doesn't take the File's place
  [ "$(echo "$output" | awk -F '\t' '$1 == "C1" { print $6 }' | tr -d '\r')" = "App" ]
  run "$msiinfo" export out.msi Registry
  [ "$status" -eq 0 ]
  name=$(echo "$output" | awk -F '\t' -v id="$c2" '$1 == id { print $4 }' | tr -d '\r')
  [ "$name" = "EventMessageFile" ]

  # CategoryMessageFile needs CategoryCount
  sed 's/ CategoryCount="3"//' eventsource.wxs > nocount.wxs
  run "$wixl" -o out.msi nocount.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "CategoryMessageFile requires CategoryCount"

  # an EventSource outside the util namespace is not the extension's
  sed 's/<util:EventSource Log="Application"/<EventSource Log="Application"/' eventsource.wxs > core.wxs
  run "$wixl" -o out.msi core.wxs
  [ "$status" -ne 0 ]
  echo "$output" | grep -F "EventSource"

  # WiX's EventSource has no Id attribute
  sed 's/<util:EventSource Log="Application"/<util:EventSource Id="app" Log="Application"/' eventsource.wxs > id.wxs
  run "$wixl" -o out.msi id.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "EventSource app: Id is not supported"

  # the remaining validations
  sed 's/Log="Application"/Log="Security"/' eventsource.wxs > security.wxs
  run "$wixl" -o out.msi security.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "Log can't be Security"

  sed 's/EventMessageFile="[^"]*"//' eventsource.wxs > nomessage.wxs
  run "$wixl" -o out.msi nomessage.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "Log, Name and EventMessageFile are required"

  sed 's/CategoryMessageFile="[^"]*"//' eventsource.wxs > nocatcount.wxs
  run "$wixl" -o out.msi nocatcount.wxs
  [ "$status" -eq 1 ]
  echo "$output" | grep -F "CategoryCount requires CategoryMessageFile"

  # all supports bits
  sed 's/SupportsWarnings="yes"/SupportsWarnings="yes" SupportsSuccessAudits="yes" SupportsFailureAudits="yes"/' eventsource.wxs > alltypes.wxs
  run "$wixl" -o out.msi alltypes.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Registry
  [ "$status" -eq 0 ]
  echo "$output" | tr -d '\r' | grep -qF "$(printf 'TypesSupported\t#31')"

  # a non-KeyPath EventSource doesn't make the component key path
  sed 's/Guid="\*"/Guid="A07E8D44-5F60-7182-BDCE-4567890123DE"/; s/ Name="other" KeyPath="yes"/ Name="other"/' eventsource.wxs > nokey.wxs
  run "$wixl" -o out.msi nokey.wxs
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Component
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | awk -F '\t' '$1 == "C2" { print $4 }')" = "0" ]
  [ -z "$(echo "$output" | awk -F '\t' '$1 == "C2" { print $6 }' | tr -d '\r')" ]
}

@test "wixl - summary template languages" {
  cd wixl
  cat >languages.wxs <<'EOF2'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE" Name="Test" Version="1.0.0" Manufacturer="Test" Language="1049"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" LANGUAGES />
    <Media Id="1" Cabinet="t.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder"><Directory Id="INSTALLDIR" Name="Test">
        <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471"><File Id="F1" Source="FoobarAppl10.exe" KeyPath="yes" /></Component>
      </Directory></Directory>
    </Directory>
    <Feature Id="Main" Level="1"><ComponentRef Id="C1" /></Feature>
  </Product>
</Wix>
EOF2
  build() { sed "s/LANGUAGES/$1/" languages.wxs >l.wxs; shift; run "$wixl" -o out.msi "$@" l.wxs; }
  template() { "$msiinfo" suminfo out.msi | grep '^Template:' | sed 's/^Template: *//'; }

  # like WiX, the template lists Package/@Languages...
  build 'Languages="1033"'
  [ "$status" -eq 0 ]
  [ "$(template)" = "Intel;1033" ]
  build 'Languages="1049, 1033"' -a x64
  [ "$status" -eq 0 ]
  [ "$(template)" = "x64;1049,1033" ]

  # ...which defaults to Product/@Language
  build ''
  [ "$status" -eq 0 ]
  [ "$(template)" = "Intel;1049" ]
  build 'Languages=""'
  [ "$status" -eq 0 ]
  [ "$(template)" = "Intel;1049" ]

  build 'Languages="en-US"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"Package Languages: invalid language 'en-US'"* ]]
  build 'Languages="1049, en-US"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"Package Languages: invalid language 'en-US'"* ]]
  build 'Languages="1049,"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"Package Languages: invalid language ''"* ]]
}

@test "wixl - Package Platform" {
  cd wixl
  cat >platform.wxs <<'EOF2'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE" Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" Platform="PLATFORM" />
    <Media Id="1" Cabinet="t.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFiles64Folder"><Directory Id="INSTALLDIR" Name="Test">
        <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471"><File Id="F1" Source="FoobarAppl10.exe" KeyPath="yes" /></Component>
      </Directory></Directory>
    </Directory>
    <Feature Id="Main" Level="1"><ComponentRef Id="C1" /></Feature>
  </Product>
</Wix>
EOF2
  build() { sed "s/PLATFORM/$1/" platform.wxs >p.wxs; shift; run "$wixl" -o out.msi "$@" p.wxs; }
  template() { "$msiinfo" suminfo out.msi | grep '^Template:' | sed 's/^Template: *//'; }
  win64() { "$msiinfo" export out.msi Component | tr -d '\r' | awk -F '\t' '$1 == "C1" { print $4 }'; }

  # like WiX, Platform sets the architecture without -a
  build x64
  [ "$status" -eq 0 ]
  [ "$(template)" = "x64;1033" ]
  [ $(( $(win64) & 256 )) -eq 256 ]
  build intel
  [ "$status" -eq 0 ]
  [ "$(template)" = "Intel;1033" ]
  [ $(( $(win64) & 256 )) -eq 0 ]

  # -a may repeat it, but not contradict it
  build x64 -a x64
  [ "$status" -eq 0 ]
  [ "$(template)" = "x64;1033" ]
  build x64 -a x86
  [ "$status" -ne 0 ]
  [[ "$output" == *"conflicts with arch"* ]]

  build arm
  [ "$status" -ne 0 ]
  [[ "$output" == *"Platform 'arm' is not supported"* ]]

  # nor the sys.BUILDARCH the sources already used
  sed 's|<Package |<?if $(sys.BUILDARCH) = x64 ?><?endif?>&|' platform.wxs >buildarch.wxs
  sed "s/PLATFORM/x64/" buildarch.wxs >p.wxs
  run "$wixl" -o out.msi p.wxs
  [ "$status" -ne 0 ]
  [[ "$output" == *"conflicts with sys.BUILDARCH 'x86'"* ]]
  run "$wixl" -o out.msi -a x64 p.wxs
  [ "$status" -eq 0 ]

  # the other supported platforms keep their -a template and Win64 defaults
  build ia64
  [ "$status" -eq 0 ]
  [ "$(template)" = "x64;1033" ]
  [ $(( $(win64) & 256 )) -eq 256 ]

  build arm64
  [ "$status" -eq 0 ]
  [ "$(template)" = "Arm64;1033" ]
  [ $(( $(win64) & 256 )) -eq 256 ]

  # an explicit Win64="no" still wins over the Platform default
  sed 's/Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471"/Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471" Win64="no"/' platform.wxs >nowin64.wxs
  sed "s/PLATFORM/x64/" nowin64.wxs >p.wxs
  run "$wixl" -o out.msi p.wxs
  [ "$status" -eq 0 ]
  [ $(( $(win64) & 256 )) -eq 0 ]

  # BUILDARCH matching the Platform/default architecture is allowed
  sed "s/PLATFORM/x86/" buildarch.wxs >p.wxs
  run "$wixl" -o out.msi p.wxs
  [ "$status" -eq 0 ]
  [ "$(template)" = "Intel;1033" ]

  # another Package may not contradict it
  sed 's|<Package InstallerVersion="200" Compressed="yes" Platform="PLATFORM" />|<Package InstallerVersion="200" Compressed="yes" Platform="x64" /><Package InstallerVersion="200" Compressed="yes" Platform="x86" />|' platform.wxs >two.wxs
  run "$wixl" -o out.msi two.wxs
  [ "$status" -ne 0 ]
  [[ "$output" == *"conflicts with Package Platform 'x64'"* ]]
}
@test "wixl - arm64 components and searches default to Win64" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/hello.txt
  cat >arm64.wxs <<EOF2
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="500" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Property Id="P1">
      <RegistrySearch Id="R1" Root="HKLM" Key="Software\Test" Name="v" Type="raw" />
    </Property>
    <Property Id="P2">
      <RegistrySearch Id="R2" Root="HKLM" Key="Software\Test" Name="v" Type="raw" Win64="no" />
    </Property>
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFiles64Folder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/hello.txt" KeyPath="yes" />
          </Component>
          <Component Id="C2" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD472" Win64="no">
            <RegistryValue Root="HKLM" Key="Software\Test" Name="v" Value="1" Type="string" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
      <ComponentRef Id="C2" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -a arm64 -o out.msi arm64.wxs
  [ "$status" -eq 0 ]

  # msidbComponentAttributes64bit = 256
  run "$msiinfo" export out.msi Component
  [ "$status" -eq 0 ]
  attr() { echo "$output" | tr -d '\r' | awk -F '\t' -v c="$1" '$1 == c { print $4 }'; }
  [ $(( $(attr C1) & 256 )) -eq 256 ]
  [ $(( $(attr C2) & 256 )) -eq 0 ]

  # msidbLocatorType64bit = 16
  run "$msiinfo" export out.msi RegLocator
  [ "$status" -eq 0 ]
  loctype() { echo "$output" | tr -d '\r' | awk -F '\t' -v s="$1" '$1 == s { print $5 }'; }
  [ $(( $(loctype R1) & 16 )) -eq 16 ]
  [ $(( $(loctype R2) & 16 )) -eq 0 ]
}

@test "wixl - UI dialogs, tab order and texts like WiX" {
  cd wixl
  cat >uifixes.wxs <<'EOF2'
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE" Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="t.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder"><Directory Id="INSTALLDIR" Name="Test">
        <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471"><File Id="F1" Source="FoobarAppl10.exe" KeyPath="yes" /></Component>
      </Directory></Directory>
    </Directory>
    <Feature Id="Main" Level="1"><ComponentRef Id="C1" /></Feature>
    <UIRef Id="WixUI_Minimal" />
    <UIRef Id="TabUI" />
  </Product>
  <Fragment>
    <UI Id="TabUI">
      <Dialog Id="TabDlg" Width="370" Height="270" Title="Tabs">
        <Control Id="Label" Type="Text" X="10" Y="10" Width="100" Height="10" Text="Label" />
        <Control Id="Path" Type="PathEdit" X="10" Y="30" Width="200" Height="18" Property="P" />
        <Control Id="Combo" Type="DirectoryCombo" X="10" Y="60" Width="200" Height="80" Property="P" Fixed="yes" Remote="yes" />
        <Control Id="Note" Type="Text" X="10" Y="90" Width="100" Height="10" TabSkip="no" Text="Note" />
        <Control Id="Vol" Type="VolumeSelectCombo" X="10" Y="110" Width="200" Height="80" Property="P" />
        <Control Id="Skip" Type="PushButton" X="80" Y="200" Width="56" Height="17" TabSkip="yes" Text="Skip" />
        <Control Id="OK" Type="PushButton" X="10" Y="200" Width="56" Height="17" Text="OK">
          <Publish Event="SelectionBrowse" Value="CancelDlg">1</Publish>
        </Control>
      </Dialog>
    </UI>
  </Fragment>
</Wix>
EOF2
  run "$wixl" -o out.msi uifixes.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]

  # dialogs that are only spawned by events are added too
  run "$msiinfo" export out.msi Dialog
  [ "$status" -eq 0 ]
  dialogs=$(echo "$output" | tr -d '\r' | tail -n +4 | cut -f1)
  for d in OutOfDiskDlg OutOfRbDiskDlg WaitForCostingDlg; do
    echo "$dialogs" | grep -qx "$d"
  done
  # the first control in the tab order gets the focus
  [ "$(echo "$output" | tr -d '\r' | awk -F '\t' '$1 == "TabDlg" { print $8 }')" = "Path" ]

  # like WiX, every control but the static ones takes part in the tab
  # order, and TabSkip overrides that; Remote is msidbControlAttributesRemoteVolume
  run "$msiinfo" export out.msi Control
  [ "$status" -eq 0 ]
  ctl=$(echo "$output" | tr -d '\r')
  nextof() { echo "$ctl" | awk -F '\t' -v c="$1" '$1 == "TabDlg" && $2 == c { print "<" $11 ">" }'; }
  [ "$(nextof Label)" = "<>" ]
  [ "$(nextof Path)" = "<Combo>" ]
  [ "$(nextof Combo)" = "<Note>" ]
  [ "$(nextof Note)" = "<Vol>" ]
  [ "$(nextof Vol)" = "<OK>" ]
  [ "$(nextof Skip)" = "<>" ]
  [ "$(nextof OK)" = "<Path>" ]
  attr=$(echo "$ctl" | awk -F '\t' '$1 == "TabDlg" && $2 == "Combo" { print $8 }')
  [ $(( attr & 0x60000 )) -eq $(( 0x60000 )) ]

  # all of WiX's UI texts, e.g. for the time remaining in ProgressDlg
  run "$msiinfo" export out.msi UIText
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | tr -d '\r' | tail -n +4 | wc -l)" -eq 51 ]
  echo "$output" | grep -q "^TimeRemaining"

  # SelectionBrowse opens a dialog too
  sed '/WixUI_Minimal/d' uifixes.wxs >browse.wxs
  run "$wixl" -o out.msi browse.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Dialog
  [ "$status" -eq 0 ]
  echo "$output" | tr -d '\r' | cut -f1 | grep -qx CancelDlg
}

@test "wixl - hidden properties" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/hello.txt
  cat >hidden.wxs <<EOF2
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Property Id="PASSWORD" Hidden="yes" />
    <Property Id="TOKEN" Value="secret" Hidden="yes" />
    <Property Id="USER" Value="admin" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/hello.txt" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi hidden.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi Property
  [ "$status" -eq 0 ]
  hidden=$(echo "$output" | awk -F '\t' '$1 == "MsiHiddenProperties" { print $2 }' | tr -d '\r')
  [ "$hidden" = "PASSWORD;TOKEN" ]
}

@test "wixl - vital files and services" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/a.txt
  echo "hello" > SourceDir/b.exe
  cat >vital.wxs <<EOF2
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" InstallScope="perMachine" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="Default" Source="SourceDir/a.txt" KeyPath="yes" />
            <File Id="NotVital" Name="b.txt" Source="SourceDir/a.txt" Vital="no" />
          </Component>
          <Component Id="C2" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD472">
            <File Id="Svc" Source="SourceDir/b.exe" KeyPath="yes" />
            <ServiceInstall Id="VitalSvc" Name="VitalSvc" Type="ownProcess"
                            Start="auto" ErrorControl="normal" Vital="yes" />
            <ServiceInstall Id="PlainSvc" Name="PlainSvc" Type="ownProcess"
                            Start="auto" ErrorControl="critical" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
      <ComponentRef Id="C2" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi vital.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi File
  [ "$status" -eq 0 ]
  attrs() { echo "$output" | awk -F '\t' -v id="$1" '$1 == id { print $7 }' | tr -d '\r'; }
  [ "$(attrs Default)" = "512" ]
  [ "$(attrs NotVital)" = "0" ]
  [ "$(attrs Svc)" = "512" ]

  run "$msiinfo" export out.msi ServiceInstall
  [ "$status" -eq 0 ]
  errctl() { echo "$output" | awk -F '\t' -v id="$1" '$1 == id { print $6 }' | tr -d '\r'; }
  # normal (1) | msidbServiceInstallErrorControlVital (0x8000)
  [ "$(errctl VitalSvc)" = "32769" ]
  # critical (3)
  [ "$(errctl PlainSvc)" = "3" ]
}

@test "wixl - secure properties" {
  mkdir -p SourceDir
  echo "hello" > SourceDir/hello.txt
  cat >secure.wxs <<EOF2
<?xml version="1.0" encoding="utf-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="ABCDDCBA-86C7-4D14-AEC0-86416A69ABDE"
           Name="Test" Version="1.0.0" Manufacturer="Test" Language="1033"
           UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes" />
    <Media Id="1" Cabinet="test.cab" EmbedCab="yes" />
    <Property Id="WIX_UPGRADE_DETECTED" Secure="yes" />
    <MajorUpgrade DowngradeErrorMessage="Newer version installed." />
    <Property Id="LISTEN_PORT" Value="9182" Secure="yes" />
    <Property Id="private" Secure="yes" />
    <Property Id="CONFIG_FILE" Secure="yes" />
    <Property Id="NOT_SECURE" Value="1" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="Test">
          <Component Id="C1" Guid="ABCDDCBA-83F1-4F22-985B-FDB3C8ABD471">
            <File Id="F1" Source="SourceDir/hello.txt" KeyPath="yes" />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Level="1">
      <ComponentRef Id="C1" />
    </Feature>
  </Product>
</Wix>
EOF2
  run "$wixl" -o out.msi secure.wxs
  [ "$status" -eq 0 ]
  echo "$output" | grep -F "Property private: Secure has no effect"

  run "$msiinfo" export out.msi Property
  [ "$status" -eq 0 ]
  secure=$(echo "$output" | awk -F '\t' '$1 == "SecureCustomProperties" { print $2 }' | tr -d '\r')
  # listed once, even when MajorUpgrade also makes it secure;
  # the private property is warned about and not passed to the server
  [ "$secure" = "WIX_UPGRADE_DETECTED;WIX_DOWNGRADE_DETECTED;LISTEN_PORT;CONFIG_FILE" ]
}

@test "wixl - WixUI_FeatureTree" {
  cd wixl
  sed 's/WixUI_Minimal/WixUI_FeatureTree/' TestUI.wxs > featuretree.wxs
  run "$wixl" -o out.msi featuretree.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]

  run "$msiinfo" export out.msi Dialog
  [ "$status" -eq 0 ]
  dialogs=$(echo "$output" | tr -d '\r' | tail -n +4 | cut -f1)
  for d in WelcomeDlg LicenseAgreementDlg CustomizeDlg BrowseDlg DiskCostDlg VerifyReadyDlg; do
    echo "$dialogs" | grep -qx "$d"
  done

  run "$msiinfo" export out.msi Control
  [ "$status" -eq 0 ]
  echo "$output" | tr -d '\r' | grep -q "$(printf '^CustomizeDlg\tTree\tSelectionTree\t25\t85\t175\t115\t7\t_BrowseProperty\t')"
  echo "$output" | tr -d '\r' | grep -q "$(printf '^BrowseDlg\tPathEdit\tPathEdit\t')"

  run "$msiinfo" export out.msi ControlEvent
  [ "$status" -eq 0 ]
  events=$(echo "$output" | tr -d '\r')
  echo "$events" | grep -q "$(printf '^WelcomeDlg\tNext\tNewDialog\tLicenseAgreementDlg\t')"
  echo "$events" | grep -q "$(printf '^LicenseAgreementDlg\tNext\tNewDialog\tCustomizeDlg\t')"
  echo "$events" | grep -q "$(printf '^CustomizeDlg\tBrowse\tSelectionBrowse\tBrowseDlg\t')"
  echo "$events" | grep -q "$(printf '^BrowseDlg\tOK\tSetTargetPath\t\[_BrowseProperty\]\t')"
  echo "$events" | grep -q "$(printf '^CustomizeDlg\tNext\tNewDialog\tVerifyReadyDlg\t')"
  echo "$events" | grep -q "$(printf '^MaintenanceTypeDlg\tChangeButton\tNewDialog\tCustomizeDlg\t')"
  echo "$events" | grep -q "$(printf '^CustomizeDlg\tBack\tNewDialog\tMaintenanceTypeDlg\tInstalled\t')"
}

@test "wixl - WixUI files from the extension and WixVariable" {
  cd wixl
  # nothing in the working directory, like WiX the extension ships them
  rm -f License.rtf
  sed 's/WixUI_Minimal/WixUI_FeatureTree/' TestUI.wxs > uifiles.wxs
  run "$wixl" -o out.msi uifiles.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Control
  echo "$output" | grep -q "Lorem ipsum"

  # WixVariable overrides the extension default; -D needs Overridable="yes"
  printf '%s' '{\rtf1 my own license}' > my.rtf
  printf '%s' '{\rtf1 the -D license}' > d.rtf
  sed 's|<UIRef Id="WixUI_FeatureTree" />|&<WixVariable Id="WixUILicenseRtf" Value="my.rtf" />|' uifiles.wxs > uivar.wxs
  grep -q 'WixVariable' uivar.wxs
  run "$wixl" -o out.msi uivar.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Control
  echo "$output" | grep -q "my own license"
  [[ "$output" != *"Lorem ipsum"* ]]
  run "$wixl" -o out.msi -D WixUILicenseRtf=d.rtf uivar.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Control
  echo "$output" | grep -q "my own license"
  [[ "$output" != *"the -D license"* ]]
  sed 's|Value="my.rtf"|Value="my.rtf" Overridable="yes"|' uivar.wxs > uiover.wxs
  run "$wixl" -o out.msi -D WixUILicenseRtf=d.rtf uiover.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Control
  echo "$output" | grep -q "the -D license"

  # a License.rtf next to the sources is still used, with a warning
  cp my.rtf License.rtf
  run "$wixl" -o out.msi uifiles.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]
  [[ "$output" == *"set WixUILicenseRtf to choose the license"* ]]
  run "$msiinfo" export out.msi Control
  echo "$output" | grep -q "my own license"
  rm License.rtf

  run "$wixl" -o out.msi -D WixUIBannerBmp=missing.bmp uifiles.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Couldn't find file missing.bmp"* ]]
}

@test "wixl - WixVariable Overridable duplicate rules" {
  cd wixl
  printf '%s' '{\rtf1 first license}' > first.rtf
  printf '%s' '{\rtf1 second license}' > second.rtf
  sed 's/WixUI_Minimal/WixUI_FeatureTree/' TestUI.wxs > wixvar-base.wxs
  sed 's|<UIRef Id="WixUI_FeatureTree" />|&<WixVariable Id="WixUILicenseRtf" Value="first.rtf" Overridable="yes" /><WixVariable Id="WixUILicenseRtf" Value="second.rtf" Overridable="yes" />|' wixvar-base.wxs > wixvar.wxs

  run "$wixl" -o out.msi wixvar.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -ne 0 ]
  [[ "$output" == *"WixVariable 'WixUILicenseRtf' is defined twice"* ]]

  # a later non-overridable definition replaces an overridable one
  sed 's|Value="second.rtf" Overridable="yes"|Value="second.rtf"|' wixvar.wxs > wixvar2.wxs
  run "$wixl" -o out.msi wixvar2.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Control
  [ "$status" -eq 0 ]
  echo "$output" | grep -q "second license"

  # a later overridable definition does not replace a non-overridable one
  sed 's|Value="first.rtf" Overridable="yes"|Value="first.rtf"|' wixvar.wxs > wixvar3.wxs
  run "$wixl" -o out.msi wixvar3.wxs --ext ui --extdir "$SRCDIR/data/ext"
  [ "$status" -eq 0 ]
  run "$msiinfo" export out.msi Control
  [ "$status" -eq 0 ]
  echo "$output" | grep -q "first license"
}

@test "wixl - AppSearch with empty Signature table" {
  cd wixl
  run "$wixl" -o out.msi appsearch.wxs
  [ "$status" -eq 0 ]

  run "$msiinfo" tables out.msi
  echo "$output" | grep "Signature"
}