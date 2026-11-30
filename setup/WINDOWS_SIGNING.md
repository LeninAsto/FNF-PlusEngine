# Windows executable metadata and signing

The Windows GitHub Actions build adds version information to PlusEngine.exe after
compilation and before packaging. It uses rcedit 4.0.1, installed in the runner's
temporary directory. The version text comes from APP_VERSION in the workflow;
the numeric Windows file version uses its first three components and a zero
fourth component. The complete version and commit are included as text.
Only the Windows CI build uses this step; local Lime builds need it explicitly.

For a local Windows build, install rcedit 4.0.1 with npm, then run:

```powershell
npm install --prefix "$env:TEMP\plusengine-rcedit" --no-save --ignore-scripts --no-package-lock rcedit@4.0.1
./setup/windows-exe-metadata.ps1 -Executable "export/release/windows/bin/PlusEngine.exe" -ResourceEditor "$env:TEMP\plusengine-rcedit\node_modules\rcedit\bin\rcedit-x64.exe" -Version "4.0.0-local"
```

Adjust the executable path to match your Lime output. Apply metadata before
signing: modifying an executable after Authenticode signing invalidates it.

## Signing

The workflow currently publishes an **unsigned** executable. A real signature
requires a trusted code-signing certificate and an appropriate signing service,
hardware token, or Windows certificate store. Do not commit private keys,
passwords, or certificate files to this repository. The CI integration depends
on the chosen provider and its access controls.

For example, on a trusted Windows machine where the certificate and private key
are available to SignTool, sign the final executable (select the certificate
by its SHA-1 thumbprint, not by an automatic match):

```powershell
signtool sign /sha1 YOUR_CERTIFICATE_THUMBPRINT /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 "path\to\PlusEngine.exe"
if ($LASTEXITCODE -ne 0) { throw "Signing failed" }
signtool verify /pa /v "path\to\PlusEngine.exe"
if ($LASTEXITCODE -ne 0) { throw "Signature verification failed" }
```

Use the timestamp service recommended by your certificate provider. Only
package the executable after signing and successful verification. Third-party
executables and DLLs in the distribution may have their own signatures and
must not be changed or re-signed indiscriminately.

A valid signature identifies the certificate's publisher and protects the
signed file from modification; it does not guarantee immediate SmartScreen
reputation. A self-signed certificate is not generally trusted by users.
Microsoft: https://learn.microsoft.com/windows/apps/package-and-deploy/smartscreen-reputation

SignPath Foundation offers a free signing program for qualifying open-source
projects: https://signpath.org/ . Eligibility and approval are not guaranteed;
review its conditions, including requirements concerning third-party components,
before applying.
