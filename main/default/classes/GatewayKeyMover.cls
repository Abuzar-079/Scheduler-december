/**
 * @description Connects a Chase gateway when an administrator saves its setting. For the test address of J.P. Morgan the
 *              client secret is moved from the setting to the external credential of this package. For a live account the
 *              setting names the named credential of the administrator, and this package keeps no secret at all.
 */
public with sharing class GatewayKeyMover {

    /**
     * @description Raised when the connection of a gateway cannot be saved as entered.
     */
    public class SetupException extends Exception {}

    /**
     * @description Returns the field in which the secret of a gateway was entered.
     * @param gateway Gateway setting.
     * @return Name of the field when the secret is kept in the external credential of this package; null otherwise.
     */
    public static String getMovedField(CredentialsSCH__c gateway) {
        return GatewayConnection.isPackaged(gateway.Named_Credential__c)
            ? CredentialsSCH__c.Password_Transkey__c.getDescribe().getLocalName()
            : null;
    }

    /**
     * @description Sets the named credential of a gateway. A secret for the test address is moved to its external
     *              credential and taken out of the setting; without a new secret the saved one stays in use.
     * @param incoming Setting about to be saved.
     * @param stored Setting as it is stored now; null for a new one.
     */
    public static void moveKeys(CredentialsSCH__c incoming, CredentialsSCH__c stored) {
        String ownConnection = incoming.Named_Credential__c;
        incoming.Named_Credential__c = null;
        if (GatewayConnection.getKind(incoming.Name) == GatewayConnection.CHASE) {
            if (GatewayConnection.isChaseTest(incoming.URL__c)) {
                connectTest(incoming, stored);
            } else {
                connectLive(incoming, ownConnection);
            }
        }
        if (stored != null && !GatewayConnection.isPackaged(incoming.Named_Credential__c)) {
            removeKeys(stored);
        }
    }

    /**
     * @description Deletes the keys of a gateway that no longer uses them. A named credential of the administrator is
     *              left alone.
     * @param gateway Gateway setting.
     */
    public static void removeKeys(CredentialsSCH__c gateway) {
        if (GatewayConnection.isPackaged(gateway.Named_Credential__c)) {
            GatewayKeyStore.remove(gateway.Named_Credential__c);
        }
    }

    private static void connectTest(CredentialsSCH__c incoming, CredentialsSCH__c stored) {
        if (String.isNotBlank(incoming.Password_Transkey__c)) {
            saveKeys(incoming);
        } else if (stored != null && String.isNotBlank(stored.Named_Credential__c)) {
            requireSameClient(incoming, stored);
            incoming.Named_Credential__c = stored.Named_Credential__c;
        }
    }

    // J.P. Morgan signs a live merchant in with a certificate, which only the administrator can add to the org.
    private static void connectLive(CredentialsSCH__c gateway, String ownConnection) {
        String name = ownConnection == null ? '' : ownConnection.trim();
        Boolean isOwn = !GatewayConnection.isPackaged(name) && !name.equalsIgnoreCase(GatewayKeyStore.getFullName(GatewayConnection.CHASE_TEST));
        if (!isOwn || !Pattern.matches('[A-Za-z][A-Za-z0-9_]*', name)) {
            throw new SetupException(
                'Enter in Named Credential the API name of the named credential that you created for your J.P. Morgan account.'
            );
        }
        if (String.isNotBlank(gateway.Password_Transkey__c)) {
            throw new SetupException('Leave the password blank: your named credential signs in to J.P. Morgan.');
        }
        gateway.Named_Credential__c = name;
    }

    // Chase expects the client ID and secret in the body of the request for a token.
    private static void saveKeys(CredentialsSCH__c gateway) {
        if (String.isBlank(gateway.Username_Login__c)) {
            throw new SetupException('Enter the client ID in Username / Login.');
        }
        gateway.Named_Credential__c = GatewayConnection.CHASE_TEST;
        requireUnused(gateway);
        GatewayKeyStore.save(gateway.Named_Credential__c, GatewayKeyStore.newClient(
            ConnectApi.CredentialAuthenticationProtocolVariant.ClientCredentialsClientSecret,
            gateway.Username_Login__c.trim(), gateway.Password_Transkey__c.trim()
        ));
        gateway.Password_Transkey__c = null;
    }

    private static void requireUnused(CredentialsSCH__c gateway) {
        List<CredentialsSCH__c> others = [
            SELECT Name
            FROM CredentialsSCH__c
            WHERE Named_Credential__c = :gateway.Named_Credential__c AND Id != :gateway.Id
            WITH USER_MODE
            LIMIT 1
        ];
        if (!others.isEmpty()) {
            throw new SetupException('The gateway "' + others[0].Name + '" already uses this connection. Edit or delete it first.');
        }
    }

    // The saved secret belongs to one client ID of the test address, so it cannot be kept when either of them changes.
    private static void requireSameClient(CredentialsSCH__c incoming, CredentialsSCH__c stored) {
        if (!GatewayConnection.isPackaged(stored.Named_Credential__c) || incoming.Username_Login__c != stored.Username_Login__c) {
            throw new SetupException('Enter the secret again: the address of the gateway or its username has changed.');
        }
    }
}
