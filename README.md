# Project Cross-Tenant Secure Access to Azure Web Apps and Azure Functions with Private Endpoints

The code in this repo creates the architecture as described in the article [Cross-tenant secure access to apps with private endpoints](https://learn.microsoft.com/azure/architecture/guide/networking/cross-tenant-secure-access-private-endpoints).

## Architecture overview

![Architecture with 2 Tenants](images/cross-tenant-secure-access-to-azure-paas-with-private-endpoints.png "Architecture Overview")
In the overview above, the "Provider" Tenant on the left runs an Azure Web App that a client in the "Consumer" Tenant on the right wants to consume in a secure way via a Private Endpoint.


## Pre-requisites
You will need 2 distinct Azure Tenants: one for the "Provider" part and one for the "Consumer" part.

It is recommended to create a new resource group in each subscription. Each subscription must use a different Microsoft Entra ID directory tenant.

## Step 1: Provider subscription (Entra ID directory 1)
  * Deploy via Bicep ``deploy/provider.bicep``
    * e.g. via AZ CLI: 

      ```bash
      az deployment group create --resource-group <resource-group-name> --template-file ./deploy/consumer.bicep --subscription <subscriptionname>
      ```

    * required parameters: 
      * the username for the Virtual Machine.
      * the password for the Virtual Machine.

  * The Bicep will deploy
    * a Web App.
    * a Virtual Network with one Subnet and a Network Security Group allowing RDP access to the Virtual Machine (*).
    * a Virtual Machine in the Subnet to test the Private Endpoint connection the the Web App.
    * the Private DNS Zone linked to the Virtual Network.
    * a Private Endpoint for the Web App with a NIC in the Subnet and registered in the Private DNS Zone. It will automatically be approved and operational.

After deploying the Provider resource, you should be able to navigate to the Web App URL.
The Web App URL is returned as an output variable of the Bicep or you retrieve it via the portal.
* Via the public Internet, you will get a 403 Forbidden page.
* Via the deployed Virtual Machine, you will get the default Web App page.

_(*) Warning: it is not recommended to expose the RDP management port 3386 on the Internet. For production environments, we recommend using a VPN or private connection._

## Step 2: Consumer subscription (Entra ID directory 2)
Next, to deploy the Consumer Tenant, get the deployed Web App Id from the Provider Tenant. It is available as output parameter of the Bicep or you can retrieve it via the portal.

  * Deploy via Bicep ``deploy/consumer.bicep``
    * e.g. via AZ CLI: 

      ```bash
      az deployment group create --resource-group <resource-group-name> --template-file ./deploy/consumer.bicep --subscription <subscriptionname>
      ```

    * required parameters: 
      * the username for the Virtual Machine.
      * the password for the Virtual Machine.
      * the Resource ID of the Provider's Web App - this can be found in the output after deploying the Provider Tenant or in the properties of the deployed Web App.

  * The Bicep will deploy
    * a Virtual Network with one Subnet and a Network Security Group allowing RDP access to the Virtual Machine (*).
    * a Virtual Machine in the Subnet to test the Private Endpoint connection the the Web App.
    * the Private DNS Zone linked to the Virtual Network
    * a Private Endpoint for the Provider's Web App with a NIC in the Subnet and registered in the Private DNS Zone. The Provider connection state will be 'pending'.

  * Deployment outputs include 
    * `vmHostname` for testing.
    * `webAppId` for the Provider's Web App resource ID.
    * `privateEndpointId` for the Consumer's Private Endpoint resource ID. 
    
Use the `webAppId` and `privateEndpointId` output values as `WebAppId` and `ExpectedPrivateEndpointId`, respectively, in Step 3, sharing the values with the Provider through an independently verified channel.

_(*) Warning: it is not recommended to expose the RDP management port 3386 on the Internet. For production environments, we recommend using a VPN or private connection._

## Step 3: Connection Approval

After deploying the Consumer Tenant, the Provider must approve the connection.

This can be done via the Azure Portal: Private Link, Pending Connections. Before approving, verify that the connection's private endpoint resource ID belongs to the intended consumer.

Alternatively, run `manual-approval/approve-pending-connection.ps1` as the Provider using Azure CLI authenticated to the Provider tenant and subscription. Obtain the expected private endpoint resource ID directly from the trusted Consumer through an independently verified channel. Verify the Consumer's tenant, subscription, resource group, and endpoint name; do not copy an arbitrary ID from the pending requests or trust a request message. Azure resource IDs identify the subscription and endpoint, but do not include the tenant ID.

Copy the `webAppId.value` and `privateEndpointId.value` values from the Step 2 deployment's `properties.outputs` into the variables below. The `privateEndpointId` output supplies the script's `ExpectedPrivateEndpointId` parameter.

```powershell
$webAppId = '<webAppId output value from Step 2>'
$expectedPrivateEndpointId = '<privateEndpointId output value from Step 2>'

.\manual-approval\approve-pending-connection.ps1 `
    -WebAppId $webAppId `
    -ExpectedPrivateEndpointId $expectedPrivateEndpointId `
    -WhatIf

# After reviewing the preview, rerun without -WhatIf and confirm the exact connection.
.\manual-approval\approve-pending-connection.ps1 `
    -WebAppId $webAppId `
    -ExpectedPrivateEndpointId $expectedPrivateEndpointId
```

The script approves only a single pending connection matching the expected endpoint ID, never the first pending request. It stops on lookup errors, missing or ambiguous matches, or a connection ID outside the specified Web App. Other requests remain untouched. After approval, verify that this connection is Approved in the Provider's Private Link view.

## Clean-up

Delete the resource group in each subscription.

## Contributing

This project welcomes contributions and suggestions.  Most contributions require you to agree to a
Contributor License Agreement (CLA) declaring that you have the right to, and actually do, grant us
the rights to use your contribution. For details, visit https://cla.opensource.microsoft.com.

When you submit a pull request, a CLA bot will automatically determine whether you need to provide
a CLA and decorate the PR appropriately (e.g., status check, comment). Simply follow the instructions
provided by the bot. You will only need to do this once across all repos using our CLA.

This project has adopted the [Microsoft Open Source Code of Conduct](https://opensource.microsoft.com/codeofconduct/).
For more information see the [Code of Conduct FAQ](https://opensource.microsoft.com/codeofconduct/faq/) or
contact [opencode@microsoft.com](mailto:opencode@microsoft.com) with any additional questions or comments.

## Trademarks

This project may contain trademarks or logos for projects, products, or services. Authorized use of Microsoft 
trademarks or logos is subject to and must follow 
[Microsoft's Trademark & Brand Guidelines](https://www.microsoft.com/en-us/legal/intellectualproperty/trademarks/usage/general).
Use of Microsoft trademarks or logos in modified versions of this project must not cause confusion or imply Microsoft sponsorship.
Any use of third-party trademarks or logos are subject to those third-party's policies.
