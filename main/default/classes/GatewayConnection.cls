/**
 * @description Finds the named credential of this package that belongs to a gateway setting. The kind of gateway comes from
 *              the name of the setting, the environment from its address or, for Stripe, from the key itself.
 */
public with sharing class GatewayConnection {

    /**
     * @description Kind of a Stripe gateway.
     */
    public static final String STRIPE = 'stripe';
    /**
     * @description Kind of a PayPal gateway.
     */
    public static final String PAYPAL = 'paypal';
    /**
     * @description Kind of a J.P. Morgan Chase gateway.
     */
    public static final String CHASE = 'chase';

    private static final List<String> KINDS = new List<String>{ PAYPAL, 'authorize', STRIPE, CHASE };

    private static final Map<String, Map<String, String>> NAMES_BY_HOST = new Map<String, Map<String, String>>{
        PAYPAL => new Map<String, String>{
            'api-m.paypal.com' => 'Axolt_PayPal',
            'api-m.sandbox.paypal.com' => 'Axolt_PayPal_Sandbox',
            'api.paypal.com' => 'Axolt_PayPal',
            'api.sandbox.paypal.com' => 'Axolt_PayPal_Sandbox'
        },
        CHASE => new Map<String, String>{ 'api-mock.payments.jpmorgan.com' => 'Axolt_Chase' }
    };

    /**
     * @description Returns the kind of gateway a setting is for. The first kind contained in the name wins.
     * @param gatewayName Name of the gateway setting.
     * @return paypal, authorize, stripe or chase; null for any other name.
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
     * @description Returns the named credential for a Stripe key. Stripe has one address; the key tells test from live.
     * @param secretKey Secret or restricted key.
     * @return Named credential, without a namespace.
     */
    public static String findByStripeKey(String secretKey) {
        return secretKey.startsWith('sk_test_') || secretKey.startsWith('rk_test_') ? 'Axolt_Stripe_Test' : 'Axolt_Stripe';
    }

    /**
     * @description Returns the named credential for the address of a PayPal or Chase gateway.
     * @param kind Kind of gateway.
     * @param url Address of the gateway.
     * @return Named credential, without a namespace; null when the package has none for the address.
     */
    public static String findByAddress(String kind, String url) {
        return NAMES_BY_HOST.get(kind).get(withoutScheme(url).toLowerCase().split('[/?#]', 2)[0]);
    }

    /**
     * @description Returns the addresses a PayPal or Chase gateway can have.
     * @param kind Kind of gateway.
     * @return Addresses, separated by commas.
     */
    public static String describeAddresses(String kind) {
        return 'https://' + String.join(new List<String>(NAMES_BY_HOST.get(kind).keySet()), ', https://');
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
