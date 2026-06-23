# --------------------------------------------------------------------------
# Purpose: Quick syntax validation of every .ps1 file in the project.
#          Run by maintainers before publishing. Requires Pester for the
#          manifest-test; install with `Install-Module Pester -Force`.
# --------------------------------------------------------------------------

Describe "Toolkit code quality checks" {
    BeforeAll {
        $script:root = Resolve-Path (Join-Path $PSScriptRoot "..")
    }

    It "Every PowerShell script parses without syntax errors" {
        $scripts = Get-ChildItem -Path $script:root -Recurse -Include *.ps1, *.psm1
        $scripts | Should -Not -BeNullOrEmpty
        foreach ($f in $scripts) {
            $errors = $null
            $null = [System.Management.Automation.PSParser]::Tokenize(
                (Get-Content -Raw $f.FullName), [ref]$errors)
            $errors.Count | Should -Be 0 -Because "$($f.FullName) must parse cleanly"
        }
    }

    It "No script contains obvious hardcoded secrets" {
        $scripts = Get-ChildItem -Path $script:root -Recurse -Include *.ps1, *.psm1
        foreach ($f in $scripts) {
            $content = Get-Content -Raw $f.FullName
            $content | Should -Not -Match '(?i)password\s*=\s*"[A-Za-z0-9!@#]{6,}"' `
                -Because "$($f.FullName) must not hardcode passwords"
        }
    }

    It "Every script starts with a header comment block" {
        $scripts = Get-ChildItem -Path $script:root -Recurse -Include *.ps1, *.psm1
        foreach ($f in $scripts) {
            $first = (Get-Content $f.FullName -TotalCount 1)
            $first | Should -Match '^\s*#' -Because "$($f.FullName) needs a header comment"
        }
    }
}