/**
 * @description Tells which named credential a gateway setting uses. Chase is the only gateway called through one: the test
 *              address of J.P. Morgan has a named credential in this package, and a live account uses the one that the
 *              administrator created, because J.P. Morgan ties it to the certificate of the merchant.
 */
public with sharing class GatewayConnection {

    /**
     * @description Kind of a J.P. Morgan Chase gateway.
     */
    public static final String CHASE = 'chase';
    /**
     * @description Named credential of this package for the test address of J.P. Morgan, without a namespace.
     */
    public static final String CHASE_TEST = 'Axolt_Chase';

    private static final String CHASE_TEST_HOST = 'api-mock.payments.jpmorgan.com';
    private static final List<String> KINDS = new List<String>{ 'authorize', CHASE };

    /**
     * @description Returns the kind of gateway a setting is for. The first kind contained in the name wins.
     * @param gatewayName Name of the gateway setting.
     * @return authorize or chase; null for any other name.
     */
    public static String getKind(String gatewayName) {
        String lowerName = gatewayName == null ? '' : gatewayName.toLowerCase();
        for (String kind : KINDS) {
            if (lowerName.contains(kind)) {
                return kind;
            }
        }
        return null;
    }

    /**
     * @description Tells whether an address is the test address of J.P. Morgan.
     * @param url Address of a Chase gateway.
     * @return True for the test address.
     */
    public static Boolean isChaseTest(String url) {
        return withoutScheme(url).toLowerCase().split('[/?#]', 2)[0] == CHASE_TEST_HOST;
    }

    /**
     * @description Tells whether a named credential belongs to this package.
     * @param namedCredential Name of the named credential.
     * @return True when the package contains it; false for one that the administrator created.
     */
    public static Boolean isPackaged(String namedCredential) {
        return CHASE_TEST.equalsIgnoreCase(namedCredential);
    }

    /**
     * @description Returns the part of an address after the host.
     * @param url Address of a gateway.
     * @return Path that starts with a slash.
     */
    public static String getPath(String url) {
        return '/' + withoutScheme(url).substringAfter('/');
    }

    private static String withoutScheme(String url) {
        String address = url == null ? '' : url.trim();
        return address.contains('://') ? address.substringAfter('://') : address;
    }
}
