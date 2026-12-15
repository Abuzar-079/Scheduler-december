/**
 * @description Moves the secret of a Stripe, PayPal or Chase gateway from the setting that an administrator saves to the
 *              external credential of this package. The setting only keeps the name of the named credential. Each named
 *              credential holds the keys of one gateway.
 */
public with sharing class GatewayKeyMover {

    // Field of the setting in which the administrator enters the value that is moved.
    private static final Map<String, Schema.SObjectField> MOVED_FIELDS = new Map<String, Schema.SObjectField>{
        GatewayConnection.STRIPE => CredentialsSCH__c.Encrypted_Key__c,
        GatewayConnection.PAYPAL => CredentialsSCH__c.Password_Transkey__c,
        GatewayConnection.CHASE => CredentialsSCH__c.Password_Transkey__c
    };

    /**
     * @description Raised when the keys of a gateway cannot be saved as entered.
     */
    public class SetupException extends Exception {}

    /**
     * @description Returns the field in which the secret of a gateway was entered.
     * @param gateway Gateway setting.
     * @return Name of the field when the secret is kept in an external credential; null otherwise.
     */
    public static String getMovedField(CredentialsSCH__c gateway) {
        Schema.SObjectField field = MOVED_FIELDS.get(GatewayConnection.getKind(gateway.Name));
        return field == null || String.isBlank(gateway.Named_Credential__c) ? null : field.getDescribe().getLocalName();
    }

    /**
     * @description Moves the secret of a gateway to its external credential and takes it out of the setting. Without a new
     *              secret the saved one stays in use.
     * @param incoming Setting about to be saved.
     * @param stored Setting as it is stored now; null for a new one.
     */
    public static void moveKeys(CredentialsSCH__c incoming, CredentialsSCH__c stored) {
        String previousName = stored == null ? null : stored.Named_Credential__c;
        incoming.Named_Credential__c = previousName;
        if (!MOVED_FIELDS.containsKey(GatewayConnection.getKind(incoming.Name))) {
            incoming.Named_Credential__c = null;
        } else if (hasNewSecret(incoming)) {
            saveKeys(incoming);
        } else if (String.isNotBlank(previousName)) {
            requireSameGateway(incoming, stored);
        }
        if (String.isNotBlank(previousName) && previousName != incoming.Named_Credential__c) {
            GatewayKeyStore.remove(previousName);
        }
    }

    /**
     * @description Deletes the keys of a gateway that is about to be deleted.
     * @param gateway Gateway setting.
     */
    public static void removeKeys(CredentialsSCH__c gateway) {
        if (String.isNotBlank(gateway.Named_Credential__c)) {
            GatewayKeyStore.remove(gateway.Named_Credential__c);
        }
    }

    private static Boolean hasNewSecret(CredentialsSCH__c gateway) {
        return String.isNotBlank((String) gateway.get(MOVED_FIELDS.get(GatewayConnection.getKind(gateway.Name))));
    }

    private static void saveKeys(CredentialsSCH__c gateway) {
        String kind = GatewayConnection.getKind(gateway.Name);
        String secret = ((String) gateway.get(MOVED_FIELDS.get(kind))).trim();
        ConnectApi.CredentialInput keys;
        if (kind == GatewayConnection.STRIPE) {
            gateway.Named_Credential__c = GatewayConnection.findByStripeKey(secret);
            keys = GatewayKeyStore.newSecretKey(secret);
        } else {
            gateway.Named_Credential__c = requireName(kind, gateway.URL__c);
            keys = newClient(gateway, secret);
        }
        requireUnused(gateway);
        GatewayKeyStore.save(gateway.Named_Credential__c, keys);
        gateway.put(MOVED_FIELDS.get(kind), null);
    }

    // PayPal expects the client ID and secret in a header, Chase in the body. PayPal settings saved by older versions hold
    // the secret encrypted with the AES key in Encrypted_Key__c, which is no longer needed once the secret is moved.
    private static ConnectApi.CredentialInput newClient(CredentialsSCH__c gateway, String secret) {
        if (String.isBlank(gateway.Username_Login__c)) {
            throw new SetupException('Enter the client ID in Username / Login.');
        }
        if (GatewayConnection.getKind(gateway.Name) == GatewayConnection.CHASE) {
            return GatewayKeyStore.newClient(
                ConnectApi.CredentialAuthenticationProtocolVariant.ClientCredentialsClientSecret, gateway.Username_Login__c.trim(), secret
            );
        }
        String plainSecret = CredentialService.readSecret(secret, gateway.Encrypted_Key__c);
        gateway.Encrypted_Key__c = null;
        return GatewayKeyStore.newClient(
            ConnectApi.CredentialAuthenticationProtocolVariant.ClientCredentialsClientSecretBasic, gateway.Username_Login__c.trim(), plainSecret
        );
    }

    private static String requireName(String kind, String url) {
        String name = GatewayConnection.findByAddress(kind, url);
        if (name == null) {
            throw new SetupException('This gateway can only be used with one of these addresses: ' + GatewayConnection.describeAddresses(kind));
        }
        return name;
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

    // The saved secret belongs to one client ID and one address, so it cannot be kept when either of them changes.
    private static void requireSameGateway(CredentialsSCH__c incoming, CredentialsSCH__c stored) {
        String kind = GatewayConnection.getKind(incoming.Name);
        Boolean isSame = kind == GatewayConnection.getKind(stored.Name);
        if (isSame && kind != GatewayConnection.STRIPE) {
            isSame = requireName(kind, incoming.URL__c) == stored.Named_Credential__c
                && incoming.Username_Login__c == stored.Username_Login__c;
        }
        if (!isSame) {
            throw new SetupException('Enter the secret again: the gateway, its address or its username has changed.');
        }
    }
}
