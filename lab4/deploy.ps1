param(
    [string]$Context = 'k3d-lab4'
)

$ErrorActionPreference = 'Stop'
$manifestDirectory = Join-Path $PSScriptRoot 'k8s'

function Invoke-Lab4Kubectl {
    & kubectl --context $Context --namespace lab4 @args
    if ($LASTEXITCODE -ne 0) {
        throw "kubectl failed with exit code $LASTEXITCODE"
    }
}

function Get-Lab4Secret {
    param([string]$Name)

    $secretJson = Invoke-Lab4Kubectl get secret $Name --ignore-not-found -o json
    if ($secretJson) {
        $secretJson | ConvertFrom-Json
    }
}

function Write-Lab4Secret {
    param(
        [ValidateSet('create', 'replace')]
        [string]$Operation,
        [object]$Secret
    )

    $Secret | ConvertTo-Json -Depth 10 | & kubectl --context $Context --namespace lab4 $Operation -f -
    if ($LASTEXITCODE -ne 0) {
        throw "Could not $Operation Secret $($Secret.metadata.name)"
    }
}

function New-Lab4Secret {
    param([string]$Name, [hashtable]$Data)

    Write-Lab4Secret create @{
        apiVersion = 'v1'
        kind = 'Secret'
        metadata = @{
            name = $Name
            namespace = 'lab4'
            labels = @{ 'app.kubernetes.io/part-of' = 'lab4' }
        }
        type = 'Opaque'
        data = $Data
    }
}

function ConvertTo-Lab4SecretValue {
    param([string]$Value)

    [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Value))
}

Invoke-Lab4Kubectl apply -f (Join-Path $manifestDirectory 'namespace.yaml')
$postgresSecret = Get-Lab4Secret 'postgres-auth'
if ($postgresSecret) {
    $postgresData = $postgresSecret.data
    if (-not $postgresData.POSTGRES_USER -or -not $postgresData.POSTGRES_PASSWORD) {
        throw 'Secret postgres-auth must contain POSTGRES_USER and POSTGRES_PASSWORD'
    }
} else {
    $postgresData = @{
        POSTGRES_USER = ConvertTo-Lab4SecretValue 'postgres'
        POSTGRES_PASSWORD = ConvertTo-Lab4SecretValue ([guid]::NewGuid().ToString('N'))
    }
    New-Lab4Secret 'postgres-auth' $postgresData
}

$hubSecret = Get-Lab4Secret 'jupyterhub-auth'
if ($hubSecret) {
    $studentPassword = $hubSecret.data.LAB_USER_PASSWORD
    if (-not $studentPassword) {
        # Reuse the password from the previous lab manifest.
        $studentPassword = $hubSecret.data.password
    }
    if (-not $studentPassword) {
        throw 'Secret jupyterhub-auth must contain LAB_USER_PASSWORD or the previous password key'
    }
} else {
    $studentPassword = ConvertTo-Lab4SecretValue ([guid]::NewGuid().ToString('N'))
}

$hubData = @{
    POSTGRES_USER = $postgresData.POSTGRES_USER
    POSTGRES_PASSWORD = $postgresData.POSTGRES_PASSWORD
    LAB_USER_PASSWORD = $studentPassword
}
if ($hubSecret) {
    $changed = $false
    foreach ($key in $hubData.Keys) {
        if ($hubSecret.data.$key -cne $hubData[$key]) {
            $hubSecret.data | Add-Member -NotePropertyName $key -NotePropertyValue $hubData[$key] -Force
            $changed = $true
        }
    }
    if ($changed) {
        Write-Lab4Secret replace $hubSecret
    }
} else {
    New-Lab4Secret 'jupyterhub-auth' $hubData
}

Invoke-Lab4Kubectl apply -f (Join-Path $manifestDirectory 'postgres-config.yaml') `
    -f (Join-Path $manifestDirectory 'jupyterhub-config.yaml') `
    -f (Join-Path $manifestDirectory 'postgres.yaml') `
    -f (Join-Path $manifestDirectory 'jupyterhub.yaml')

Invoke-Lab4Kubectl rollout status deployment/postgres --timeout=180s
Invoke-Lab4Kubectl rollout status deployment/jupyterhub --timeout=180s
Invoke-Lab4Kubectl get 'deployment,pod,service,pvc' --show-labels
