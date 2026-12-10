[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$CsvPath = "C:\Scripts\usuarios.csv",
    [string]$BaseOU  = "OU=Users,OU=Admiral Tech,DC=lab,DC=local",
    [string]$Dominio = "lab.local"
)

Import-Module ActiveDirectory
$clave = Read-Host "Password inicial para los usuarios nuevos" -AsSecureString
$creados = 0; $omitidos = 0

foreach ($u in Import-Csv -Path $CsvPath) {
    $sam   = $u.Usuario
    $dep   = $u.Departamento
    $ou    = "OU=$dep,$BaseOU"
    $grupo = "GG_$dep"

    if (Get-ADUser -Filter "SamAccountName -eq '$sam'") {
        Write-Host "Ya existe: $sam (se omite)" -ForegroundColor Yellow
        $omitidos++; continue
    }
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$ou'")) {
        Write-Host "No existe la OU para $sam : $ou (se omite)" -ForegroundColor Red
        $omitidos++; continue
    }

    New-ADUser -Name "$($u.Nombre) $($u.Apellido)" `
        -GivenName $u.Nombre -Surname $u.Apellido `
        -SamAccountName $sam -UserPrincipalName "$sam@$Dominio" `
        -Path $ou -AccountPassword $clave `
        -Enabled $true -ChangePasswordAtLogon $false
    $creados++

    if (Get-ADGroup -Filter "Name -eq '$grupo'") {
        Add-ADGroupMember -Identity $grupo -Members $sam
    } else {
        Write-Host "No existe el grupo $grupo : $sam queda sin grupo" -ForegroundColor Yellow
    }
}

Write-Host "Listo. Creados: $creados  Omitidos: $omitidos" -ForegroundColor Green