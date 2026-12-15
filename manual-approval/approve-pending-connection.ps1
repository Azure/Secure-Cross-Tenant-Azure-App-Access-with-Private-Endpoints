# Script to approve a pending private endpoint connection for a specified Web App.
# This should be executed by the PROVIDER.

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('(?i)\A/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/\s]+/providers/Microsoft\.Web/sites/[^/\s]+\z')]
    [string]$WebAppId,

    [Parameter(Mandatory)]
    [ValidatePattern('(?i)\A/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/\s]+/providers/Microsoft\.Network/privateEndpoints/[^/\s]+\z')]
    [string]$ExpectedPrivateEndpointId
)

# Obtain the expected endpoint ID from the trusted consumer, not the pending request list.
$connectionJson = az network private-endpoint-connection list --id $WebAppId --output json --only-show-errors
if ($LASTEXITCODE -ne 0) {
    throw 'Failed to list private endpoint connections. No connection was approved.'
}

$connections = $connectionJson | ConvertFrom-Json -ErrorAction Stop
$pePendingMatches = @($connections | Where-Object {
    $_.properties.privateEndpoint.id -ieq $ExpectedPrivateEndpointId -and
    $_.properties.privateLinkServiceConnectionState.status -ieq 'Pending'
})

if ($pePendingMatches.Count -ne 1) {
    throw "Expected exactly one pending connection for '$ExpectedPrivateEndpointId'; found $($pePendingMatches.Count). No connection was approved."
}

$connectionId = [string]$pePendingMatches[0].id
$expectedConnectionPattern = '\A' + [regex]::Escape($WebAppId) + '/privateEndpointConnections/[^/\s]+\z'
if ($connectionId -inotmatch $expectedConnectionPattern) {
    throw 'The connection ID does not belong to the specified Web App. No connection was approved.'
}

if ($PSCmdlet.ShouldProcess(
    "$connectionId (consumer endpoint: $ExpectedPrivateEndpointId)",
    'Approve private endpoint connection'
)) {
    az network private-endpoint-connection approve --description 'Approved' --id $connectionId --output none --only-show-errors
    if ($LASTEXITCODE -ne 0) {
        throw 'Private endpoint connection approval failed. Check its state before retrying.'
    }
}