/**
 * @description Tests the signed tokens used in self check-in QR codes.
 */
@IsTest
private class CheckinTokenServiceTest {
    private static final String EVENT_ID = Event__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix() + '000000000001';

    @IsTest
    static void shouldAcceptTokenItIssued() {
        System.runAs(currentUser()) {
            Test.startTest();
            Map<String, Object> result = CheckinTokenService.validateToken(CheckinTokenService.generateToken(EVENT_ID));
            Test.stopTest();

            Assert.areEqual(true, result.get('valid'), 'A fresh token should be valid: ' + result.get('reason'));
            Assert.areEqual(Id.valueOf(EVENT_ID), Id.valueOf((String) result.get('eventId')), 'The token should name its event');
        }
    }

    @IsTest
    static void shouldReuseOneKeyPerOrg() {
        System.runAs(currentUser()) {
            Test.startTest();
            CheckinTokenService.generateToken(EVENT_ID);
            String firstKey = storedKey();
            CheckinTokenService.generateToken(EVENT_ID);
            Test.stopTest();

            Assert.isTrue(String.isNotBlank(firstKey), 'A signing key should be created on first use');
            Assert.areEqual(firstKey, storedKey(), 'The signing key should not change afterwards');
        }
    }

    @IsTest
    static void shouldRejectTamperedToken() {
        System.runAs(currentUser()) {
            String token = CheckinTokenService.generateToken(EVENT_ID);
            List<String> parts = readToken(token).split(':');

            Test.startTest();
            Map<String, Object> changedExpiry = CheckinTokenService.validateToken(
                writeToken(parts[0] + ':' + (Long.valueOf(parts[1]) + 60000) + ':' + parts[2])
            );
            Map<String, Object> changedCase = CheckinTokenService.validateToken(
                writeToken(parts[0] + ':' + parts[1] + ':' + parts[2].swapCase())
            );
            Test.stopTest();

            Assert.areEqual('Invalid signature', changedExpiry.get('reason'), 'A changed expiry should be detected');
            Assert.areEqual('Invalid signature', changedCase.get('reason'), 'The signature should be case sensitive');
        }
    }

    @IsTest
    static void shouldRejectExpiredToken() {
        System.runAs(currentUser()) {
            CheckinTokenService.generateToken(EVENT_ID);
            String payload = EVENT_ID + ':' + DateTime.now().addMinutes(-1).getTime();
            Blob mac = Crypto.generateMac('hmacSHA256', Blob.valueOf(payload), EncodingUtil.base64Decode(storedKey()));

            Test.startTest();
            Map<String, Object> result = CheckinTokenService.validateToken(
                writeToken(payload + ':' + EncodingUtil.base64Encode(mac).left(16))
            );
            Test.stopTest();

            Assert.areEqual(false, result.get('valid'), 'An expired token should be refused');
            Assert.areEqual('Token expired', result.get('reason'), 'The reason should be the expiry');
        }
    }

    @IsTest
    static void shouldRejectMalformedToken() {
        System.runAs(currentUser()) {
            Test.startTest();
            Map<String, Object> incomplete = CheckinTokenService.validateToken(writeToken('only-one-part'));
            Map<String, Object> missing = CheckinTokenService.validateToken(null);
            Test.stopTest();

            Assert.areEqual('Malformed token', incomplete.get('reason'), 'Incomplete tokens should be refused');
            Assert.areEqual(false, missing.get('valid'), 'A missing token should be refused');
        }
    }

    private static String storedKey() {
        return CredentialsSCH__c.getInstance('SchedulerCheckinSigningKey').Encrypted_Key__c;
    }

    private static String readToken(String token) {
        String padded = token.replace('-', '+').replace('_', '/');
        return EncodingUtil.base64Decode(padded.rightPad(Integer.valueOf(Math.ceil(padded.length() / 4.0)) * 4, '=')).toString();
    }

    private static String writeToken(String raw) {
        return EncodingUtil.base64Encode(Blob.valueOf(raw)).replace('+', '-').replace('/', '_').replace('=', '');
    }

    private static User currentUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}
