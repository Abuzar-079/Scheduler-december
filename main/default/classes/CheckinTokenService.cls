/**
 * @description Creates and verifies the signed tokens embedded in self check-in QR codes.
 *              The signing key is random per org and stored in the protected CredentialsSCH__c custom setting, so it
 *              is never present in source code. An administrator creates it with the first check-in code; after that
 *              all staff can issue codes without any right to change the protected settings.
 */
public with sharing class CheckinTokenService {
    private static final String KEY_NAME = 'SchedulerCheckinSigningKey';
    private static final Integer VALID_HOURS = 24;
    private static final Integer SIGNATURE_LENGTH = 16;

    /**
     * @description Builds a URL-safe token for an event that stays valid for 24 hours.
     * @param eventId Event the attendee checks in to.
     * @return Signed token.
     */
    public static String generateToken(Id eventId) {
        Long expiry = DateTime.now().addHours(VALID_HOURS).getTime();
        String payload = eventId + ':' + expiry;
        String raw = payload + ':' + sign(payload, getOrCreateKey());
        return EncodingUtil.base64Encode(Blob.valueOf(raw)).replace('+', '-').replace('/', '_').replace('=', '');
    }

    /**
     * @description Returns the page that the QR codes open: the one an administrator entered in Check-In Page URL of the
     *              System Code settings, or else the Self Check-In tab of this org.
     * @return Address that starts with https://, without a token.
     */
    public static String getPageUrl() {
        for (SystemCode__c setting : SystemCode__c.getAll().values()) {
            if (setting.Check_In_Page_URL__c != null && setting.Check_In_Page_URL__c.startsWithIgnoreCase('https://')) {
                return setting.Check_In_Page_URL__c;
            }
        }
        return 'https://' + DomainCreator.getLightningHostname() + '/lightning/n/' + GatewayKeyStore.getFullName('SelfCheckIn');
    }

    /**
     * @description Verifies a token's structure, signature and expiry.
     * @param token Token read from the QR code.
     * @return Map holding valid, eventId and reason.
     */
    public static Map<String, Object> validateToken(String token) {
        Map<String, Object> result = new Map<String, Object>{ 'valid' => false, 'eventId' => null, 'reason' => '' };
        try {
            List<String> parts = decode(token).split(':');
            if (parts.size() != 3) {
                result.put('reason', 'Malformed token');
                return result;
            }
            String eventId = parts[0];
            Long expiry = Long.valueOf(parts[1]);
            String key = getStoredKey();
            if (String.isBlank(key) || !sign(eventId + ':' + expiry, key).equals(parts[2])) {
                result.put('reason', 'Invalid signature');
                return result;
            }
            if (DateTime.now().getTime() > expiry) {
                result.put('reason', 'Token expired');
                return result;
            }
            result.put('valid', true);
            result.put('eventId', eventId);
        } catch (Exception e) {
            result.put('reason', e.getMessage());
        }
        return result;
    }

    private static String decode(String token) {
        String padded = token.replace('-', '+').replace('_', '/');
        Integer remainder = Math.mod(padded.length(), 4);
        if (remainder > 1) {
            padded = padded.rightPad(padded.length() + 4 - remainder, '=');
        }
        return EncodingUtil.base64Decode(padded).toString();
    }

    private static String sign(String payload, String key) {
        Blob hmac = Crypto.generateMac('hmacSHA256', Blob.valueOf(payload), EncodingUtil.base64Decode(key));
        return EncodingUtil.base64Encode(hmac).left(SIGNATURE_LENGTH);
    }

    private static String getStoredKey() {
        CredentialsSCH__c setting = CredentialsSCH__c.getInstance(KEY_NAME);
        return setting == null ? null : setting.Encrypted_Key__c;
    }

    private static String getOrCreateKey() {
        String key = getStoredKey();
        if (String.isNotBlank(key)) {
            return key;
        }
        if (!Schema.sObjectType.CredentialsSCH__c.isCreateable()
            || !Schema.sObjectType.CredentialsSCH__c.isUpdateable()
            || !Schema.sObjectType.CredentialsSCH__c.fields.Encrypted_Key__c.isCreateable()) {
            String message = 'Check-in codes are not set up yet. Ask an administrator to generate the first one.';
            AuraHandledException notSetUp = new AuraHandledException(message);
            notSetUp.setMessage(message);
            throw notSetUp;
        }
        CredentialsSCH__c setting = CredentialsSCH__c.getInstance(KEY_NAME);
        if (setting == null) {
            setting = new CredentialsSCH__c(Name = KEY_NAME, Type__c = 'Checkin');
        }
        key = EncodingUtil.base64Encode(Crypto.generateAesKey(256));
        setting.Encrypted_Key__c = key;
        upsert as user setting;
        return key;
    }
}
