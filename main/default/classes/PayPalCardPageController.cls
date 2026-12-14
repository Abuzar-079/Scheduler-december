/**
 * @description Server side of the page that hosts PayPal's card fields. It reads the PayPal client ID from the stored
 *              credentials, so the browser never supplies a value that ends up in a script address.
 */
public with sharing class PayPalCardPageController {
    private static final Pattern CLIENT_ID_FORMAT = Pattern.compile('[A-Za-z0-9_-]+');
    private static final Pattern CURRENCY_FORMAT = Pattern.compile('[A-Z]{3}');
    private static final String DEFAULT_CURRENCY = 'USD';

    /**
     * @description PayPal client ID of the selected gateway. It is public: PayPal expects it in the page source.
     */
    public String clientId { get; private set; }
    /**
     * @description ISO code of the currency the card fields are loaded for.
     */
    public String currencyCode { get; private set; }
    /**
     * @description True when the client ID and the currency are well formed.
     */
    public Boolean isConfigured { get; private set; }

    /**
     * @description Loads the gateway named in the page address.
     */
    public PayPalCardPageController() {
        Map<String, String> parameters = ApexPages.currentPage().getParameters();
        RegistrationPaymentController.GatewayConfigWrapper config =
            RegistrationPaymentController.getGatewayConfiguration(parameters.get('gateway'), null);
        clientId = String.isBlank(config.apiLoginId) ? '' : config.apiLoginId.trim();
        currencyCode = String.isBlank(parameters.get('currency')) ? DEFAULT_CURRENCY : parameters.get('currency').trim().toUpperCase();
        isConfigured = CLIENT_ID_FORMAT.matcher(clientId).matches() && CURRENCY_FORMAT.matcher(currencyCode).matches();
    }
}
