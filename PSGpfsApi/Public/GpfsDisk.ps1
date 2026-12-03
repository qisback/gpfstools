function Get-GpfsDisk {
    [CmdletBinding(DefaultParameterSetName = 'All')]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$FilesystemName,

        [Parameter(Mandatory, ParameterSetName = 'ByName', Position = 1)]
        [string]$DiskName
    )

    if ($PSCmdlet.ParameterSetName -eq 'ByName') {
        Invoke-GpfsApiRequest -Method GET -Endpoint "filesystems/$FilesystemName/disks/$DiskName"
    }
    else {
        Invoke-GpfsApiRequest -Method GET -Endpoint "filesystems/$FilesystemName/disks"
    }
}

function Add-GpfsDisk {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$FilesystemName,

        [Parameter(Mandatory)]
        [hashtable]$Settings
    )

    if ($PSCmdlet.ShouldProcess($FilesystemName, 'Add disk')) {
        Invoke-GpfsApiRequest -Method POST -Endpoint "filesystems/$FilesystemName/disks" -Body $Settings
    }
}

function Remove-GpfsDisk {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$FilesystemName,

        [Parameter(Mandatory, Position = 1)]
        [string]$DiskName
    )

    if ($PSCmdlet.ShouldProcess($DiskName, 'Remove disk')) {
        Invoke-GpfsApiRequest -Method DELETE -Endpoint "filesystems/$FilesystemName/disks/$DiskName"
    }
}
