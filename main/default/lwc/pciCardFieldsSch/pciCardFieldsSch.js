import { LightningElement, api, track } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import { startTimer } from 'c/schedulerUtilsSch';
import getGatewayConfiguration from '@salesforce/apex/RegistrationPaymentController.getGatewayConfiguration';
import createPayPalOrder from '@salesforce/apex/RegistrationPaymentController.createPayPalOrder';

// Messages are accepted only from Salesforce-hosted frames (the PayPal Visualforce page) and from Authorize.Net.
const TRUSTED_FRAME_DOMAINS = ['force.com', 'salesforce.com', 'site.com', 'salesforce-sites.com'];
const AUTHORIZE_NET_DOMAINS = ['authorize.net'];
const PAYPAL_MESSAGE_TYPES = new Set(['VF_READY', 'CREATE_ORDER', 'ON_APPROVE', 'FIELDS_READY', 'PAYPAL_ERROR']);

function originMatches(origin, domains) {
    if (!origin || origin === 'null') {
        return false;
    }
    if (origin === window.location.origin) {
        return true;
    }
    let url;
    try {
        url = new URL(origin);
    } catch {
        return false;
    }
    const host = url.hostname;
    return url.protocol === 'https:' && domains.some((domain) => host === domain || host.endsWith('.' + domain));
}
//import getPaymentProfiles from '@salesforce/apex/RegistrationPaymentController.getPaymentProfiles';
//import resolveCountryAndStateCodes from '@salesforce/apex/RegistrationPaymentController.resolveCountryAndStateCodes';
//import getHostedFormToken from '@salesforce/apex/RegistrationPaymentController.getHostedFormToken';
export default class PciCardFieldsSch extends LightningElement {
    _gatewayId = '';

    _accountId = '';
    _countryCode = '';

    @track hostedFormToken = '';
    @track isLoadingAuthNet = false;
    @track authNetActionUrl = 'https://test.authorize.net/payment/payment';
    authNetPendingPromise = null;
    @track authNetWrapperUrl = '';
    
    get isAuthorizeNet() {
        return this.activeGatewayName.toLowerCase().includes('authorize');
    }

    @api
    get countryCode() {
        return this._countryCode;
    }
    set countryCode(val) {
        if (!val) {
            this._countryCode = '';
            return;
        }
        const raw = String(val).trim();
        if (raw.length === 2) {
            this._countryCode = raw.toUpperCase();
        } /*else {
            resolveCountryAndStateCodes({ countryName: raw, stateName: '' })
                .then(res => {
                    if (res && res.countryCode) {
                        this._countryCode = res.countryCode;
                    }
                })
                .catch(err => {
                    this._countryCode = raw;
                });
        }*/
    }

    @api
    get accountId() {
        return this._accountId;
    }
    set accountId(val) {
        this.applyAccountId(val);
    }

    @api
    get customer() {
        return this._accountId;
    }
    set customer(val) {
        this.applyAccountId(val);
    }

    @api
    get gatewayId() {
        return this._gatewayId;
    }
    set gatewayId(val) {
        this.applyGatewayId(val);
    }

    @api
    get payGate() {
        return this._gatewayId;
    }
    set payGate(val) {
        this.applyGatewayId(val);
    }

    @api gatewayName = '';
    @api publishableKey = '';
    @api orgId;
    @api amount = 0;
    @api currency = '';
    _saveForFuture = false;
    @api
    get saveForFuture() {
        return this._saveForFuture;
    }
    set saveForFuture(value) {
        this._saveForFuture = value;
    }
    @api disabled = false;

    _selectedPaymentProfile = '';
    @api
    get selectedPaymentProfile() {
        return this._selectedPaymentProfile;
    }
    set selectedPaymentProfile(value) {
        this._selectedPaymentProfile = value;
    }
    _paymentProfileOptions = [];
    @api
    get paymentProfileOptions() {
        return this._paymentProfileOptions;
    }
    set paymentProfileOptions(value) {
        this._paymentProfileOptions = value;
    }

    _cardName = '';
    @api
    get cardName() {
        return this._cardName;
    }
    set cardName(value) {
        this._cardName = value;
    }
    @api cardType = '';
    @api email = '';
    @api cardNumber = '';
    @api expMonth = '';
    @api expYear = '';
    @api cvv = '';
    @api vfFrameUrl = '/apex/PayPalCardPaymentVFSCh';
    @api billingAddress;

    @track resolvedGatewayName = '';
    @track resolvedGatewayType = '';
    @track resolvedPublishableKey = '';
    @track resolvedGatewayId = '';
    @track stripeInstance = null;
    @track stripeElementsInstance = null;
    @track stripeCardElement = null;

    paypalPendingPromise = null;
    isMountingStripe = false;
    handleAuthorizeNetMessageBound = null;

    applyAccountId(val) {
        if (this._accountId !== val) {
            this._accountId = val;
            this.fetchProfiles();
        }
    }

    applyGatewayId(val) {
        if (this._gatewayId !== val) {
            this._gatewayId = val;
            this.resetGatewayState();
            this.fetchGatewayDetails();
            this.fetchProfiles();
        }
    }

 connectedCallback() {
    this.handleAuthorizeNetMessageBound = this.handleAuthorizeNetMessage.bind(this);
    this.handlePayPalMessageBound = this.handlePayPalMessage.bind(this);

    window.addEventListener('message', this.handleAuthorizeNetMessageBound);
    window.addEventListener('message', this.handlePayPalMessageBound);

    this.fetchGatewayDetails();
    this.fetchProfiles();
}

disconnectedCallback() {
    if (this.handleAuthorizeNetMessageBound) {
        window.removeEventListener('message', this.handleAuthorizeNetMessageBound);
    }
    if (this.handlePayPalMessageBound) {
        window.removeEventListener('message', this.handlePayPalMessageBound);
    }
    this.resetGatewayState();
}

    renderedCallback() {
        if (this.isStripe && !this.stripeCardElement && !this.disabled && !this.isMountingStripe && this.isNotUsingSavedProfile) {
            if (this.resolvedPublishableKey || this.publishableKey) {
                this.initStripeElements();
            }
        }
    }

    resetGatewayState() {
        if (this.stripeCardElement) {
            try {
                this.stripeCardElement.unmount();
                this.stripeCardElement.destroy();
            } catch {
                // ignore unmount error
            }
            this.stripeCardElement = null;
        }
        this.stripeInstance = null;
        this.stripeElementsInstance = null;
        this.isMountingStripe = false;
        this.resolvedGatewayName = '';
        this.resolvedGatewayType = '';
        this.resolvedPublishableKey = '';
        this.resolvedGatewayId = '';
    }

    async fetchGatewayDetails() {
        const queryId = this._gatewayId || this.gatewayName;
        if (!queryId) return;
        try {
            const config = await getGatewayConfiguration({ 
                gatewayId: queryId || '', 
                gatewayName: this.gatewayName || '' 
            });
            if (config) {
                if (config.gatewayName) this.resolvedGatewayName = config.gatewayName;
                if (config.gatewayType) this.resolvedGatewayType = config.gatewayType;
                if (config.publishableKey) this.resolvedPublishableKey = config.publishableKey || config.apiLoginId || '';
                this.resolvedGatewayId = config.gatewayId || queryId;

                if (this.isStripe && this.isNotUsingSavedProfile) {
                    startTimer(() => {
                        this.initStripeElements();
                    }, 100);
                } else if (this.isPayPal && this.isNotUsingSavedProfile) {
                    startTimer(() => {
                        this.handleIframeLoaded();
                    }, 100);
                } /*else if (this.isAuthorizeNet && this.isNotUsingSavedProfile) {
                    setTimeout(() => { this.initAuthorizeNetHosted(); }, 100);
                }*/
            }
        } catch (err) {
            console.warn('>> [pciCardFields] Notice fetching gateway configuration:', err);
        }
    }

    async fetchProfiles() {
        if (!this._accountId) {
            this._paymentProfileOptions = [{ label: 'New Card', value: 'New Card' }];
            return;
        }
        try {
            //const profiles = await getPaymentProfiles({ accountId: this._accountId, gatewayId: this._gatewayId || '' });
            const options = [{ label: 'New Card', value: 'New Card' }];
            /*if (Array.isArray(profiles) && profiles.length > 0) {
                profiles.forEach(p => {
                    const cardType = p.Card_Type__c || 'Card';
                    const last4 = p.Last_Four_Digits__c || (p.Card_Number__c ? p.Card_Number__c.slice(-4) : 'XXXX');
                    const label = `${cardType} ending with ${last4}`;
                    options.push({
                        label: label,
                        value: p.Instrument_ID__c || p.Id
                    });
                });
            }*/
            this._paymentProfileOptions = options;
            this._selectedPaymentProfile = 'New Card';
        } catch (err) {
            console.warn('>> [pciCardFields] Notice fetching payment profiles:', err);
            this._paymentProfileOptions = [{ label: 'New Card', value: 'New Card' }];
        }
    }

    get hasPaymentProfiles() {
        return Array.isArray(this.paymentProfileOptions) && this.paymentProfileOptions.length > 0;
    }

    get selectedProfile() {
        return this.selectedPaymentProfile || 'New Card';
    }

    get profileOptions() {
        if (this.paymentProfileOptions && this.paymentProfileOptions.length > 0) {
            return this.paymentProfileOptions;
        }
        return [{ label: 'New Card', value: 'New Card' }];
    }

    get isUsingSavedProfile() {
        if (!this.selectedPaymentProfile) return false;
        const val = String(this.selectedPaymentProfile).toLowerCase().trim();
        return val !== '' && val !== 'new' && val !== 'new card' && val !== 'new_card';
    }

    get isNotUsingSavedProfile() {
        return !this.isUsingSavedProfile;
    }

    get activeGatewayName() {
        return this.resolvedGatewayType || this.resolvedGatewayName || (typeof this._gatewayId === 'string' && !this._gatewayId.startsWith('a0') ? this._gatewayId : '') || this.gatewayName || '';
    }

    get isStripe() {
        return this.activeGatewayName.toLowerCase().includes('stripe');
    }

    get isPayPal() {
        return this.activeGatewayName.toLowerCase().includes('paypal');
    }

    get isStandard() {
        return !this.isStripe && !this.isPayPal;
    }

    get cardTypeOptions() {
        return [
            { label: 'Visa', value: 'Visa' },
            { label: 'MasterCard', value: 'MasterCard' },
            { label: 'American Express', value: 'American Express' },
            { label: 'Discover', value: 'Discover' }
        ];
    }

    get monthOptions() {
        return Array.from({ length: 12 }, (_, i) => {
            const val = String(i + 1).padStart(2, '0');
            return { label: val, value: val };
        });
    }

    get yearOptions() {
        const currentYear = new Date().getFullYear();
        return Array.from({ length: 15 }, (_, i) => {
            const val = String(currentYear + i);
            return { label: val, value: val };
        });
    }

    // --------------------------------------------------------------------------
    // Event Handlers for Profile & Checkbox
    // --------------------------------------------------------------------------
    handleProfileChange(event) {
        this._selectedPaymentProfile = event.target.value;
        this.dispatchEvent(new CustomEvent('profilechange', {
            detail: { value: this.selectedPaymentProfile }
        }));
    }

    handleSaveCardToggle(event) {
        this._saveForFuture = event.target.checked;
        this.dispatchEvent(new CustomEvent('savecardtoggle', {
            detail: { checked: this.saveForFuture, value: this.saveForFuture }
        }));
    }

    // --------------------------------------------------------------------------
    // Stripe Elements Initialization & Tokenization
    // --------------------------------------------------------------------------
    async initStripeElements() {
        if (this.isMountingStripe || this.isUsingSavedProfile) return;
        this.isMountingStripe = true;

        try {
            if (!window.Stripe) {
                await loadScript(this, 'https://js.stripe.com/v3/');
            }
            let key = this.resolvedPublishableKey || this.publishableKey;
            if (!key && this._gatewayId) {
                const config = await getGatewayConfiguration({ gatewayId: this._gatewayId, gatewayName: this.gatewayName || '' });
                key = config?.publishableKey || config?.apiLoginId || '';
                this.resolvedGatewayName = config?.gatewayName || '';
                this.resolvedPublishableKey = key;
            }

            if (window.Stripe && key) {
                if (!this.stripeInstance) {
                    this.stripeInstance = window.Stripe(key.trim());
                    this.stripeElementsInstance = this.stripeInstance.elements();
                }

                if (this.stripeCardElement) {
                    try {
                        this.stripeCardElement.unmount();
                        this.stripeCardElement.destroy();
                    } catch {
                        // ignore
                    }
                    this.stripeCardElement = null;
                }

                startTimer(() => {
                    const container = this.template.querySelector('.stripe-element-wrapper');
                    if (container) {
                        while (container.firstChild) {
                            container.removeChild(container.firstChild);
                        }
                        this.stripeCardElement = this.stripeElementsInstance.create('card', {
                            style: {
                                base: {
                                    color: '#0f172a',
                                    fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif',
                                    fontSize: '15px',
                                    '::placeholder': { color: '#94a3b8' }
                                }
                            }
                        });
                        this.stripeCardElement.mount(container);
                    }
                    this.isMountingStripe = false;
                }, 150);
            } else {
                this.isMountingStripe = false;
            }
        } catch (e) {
            console.error('>> [pciCardFields] Stripe Elements Init Notice:', e);
            this.isMountingStripe = false;
        }
    }

    paypalIframeWindow = null;
    // Origin of the PayPal frame, learned from its first trusted message; messages are only posted to it.
    paypalOrigin = null;

    getPayPalTargetWindow() {
        const iframe = this.template.querySelector('iframe.paypal-iframe');
        if (iframe && iframe.contentWindow) {
            return iframe.contentWindow;
        }
        return this.paypalIframeWindow;
    }

    postToPayPal(payload) {
        const targetWindow = this.getPayPalTargetWindow();
        if (!targetWindow || !this.paypalOrigin) {
            // The frame announces itself with VF_READY, which sends the setup again once its origin is known.
            return;
        }
        try {
            const cleanData = JSON.parse(JSON.stringify(payload));
            targetWindow.postMessage(cleanData, this.paypalOrigin);
        } catch (err) {
            console.error('>> [pciCardFields] postToPayPal Error:', err);
        }
    }

    // --------------------------------------------------------------------------
    // PayPal Iframe Communication (LWS Structured Clone Safe)
    // --------------------------------------------------------------------------
    async handleIframeLoaded(event) {
        if (event && event.source) {
            this.paypalIframeWindow = event.source;
        }

        try {
            let clientId = '';
            const queryId = this._gatewayId || this.gatewayName;
            if (queryId) {
                try {
                    const config = await getGatewayConfiguration({ gatewayId: queryId, gatewayName: this.gatewayName || '' });
                    if (config && config.apiLoginId) {
                        clientId = config.apiLoginId;
                    }
                } catch (e) {
                    console.warn('>> [pciCardFields] getGatewayConfiguration notice:', e);
                }
            }
            if (clientId) {
                this.postToPayPal({
                    type: 'INIT_PAYPAL',
                    clientId: String(clientId).trim(),
                    amount: this.amount,
                    currency: this.currency,
                    countryCode: this.countryCode
                });
            }
        } catch (err) {
            console.error('>> [pciCardFields] PayPal Init Notice:', err);
        }
    }

    handleIframeMouseDown(event) {
        const iframe = event.target;
        if (iframe) {
            startTimer(() => {
                try {
                    iframe.focus();
                } catch {
                    // Focus is a convenience only; the field still works when the browser refuses it.
                }
            }, 0);
        }
    }

    async handlePayPalMessage(event) {
        const data = event.data;
        if (!data || typeof data !== 'object') return;
        if (!PAYPAL_MESSAGE_TYPES.has(data.type) || !originMatches(event.origin, TRUSTED_FRAME_DOMAINS)) return;
        this.paypalOrigin = event.origin;
        // if (!data) return;

      
        // if (typeof data === 'string') {
        //     try {
        //         data = JSON.parse(data);
        //     } catch {
        //         return; 
        //     }
        // }

        // if (typeof data !== 'object') return;

        // const trustedOrigin = event.origin && (
        //     event.origin.endsWith('.vf.force.com') ||
        //     event.origin.includes('paypal.com')
        // );
        // if (!trustedOrigin) {
        //     console.warn('>> [pciCardFields] Ignored message from untrusted origin:', event.origin);
        //     return;
        // }

        // console.log('>> [pciCardFields] FULL Payment Message Event Data:', JSON.stringify(data));

        // if (data.action === "transactResponse") {
        //     let response = typeof data.response === 'string' ? JSON.parse(data.response) : (data.response || data);
            
        //     if (response.transId) {
        //         const tokenData = {
        //             success: true,
        //             token: 'HOSTED|' + response.transId,
        //             gateway: 'Authorize.Net',
        //             saveForFuture: this.saveForFuture
        //         };

        //         if (this.authNetPendingPromise) {
        //             this.authNetPendingPromise.resolve(tokenData);
        //             this.authNetPendingPromise = null;
        //         } else {
        //             this.dispatchEvent(new CustomEvent('iframepaymentsuccess', { detail: tokenData }));
        //         }
        //     } else {
        //         if (this.authNetPendingPromise) {
        //             this.authNetPendingPromise.reject(new Error('Transaction declined or canceled.'));
        //         }
        //     }
        //     return;
        // }

        if (event.source) {
            this.paypalIframeWindow = event.source;
        }

        if (data.type === 'VF_READY') {
            this.handleIframeLoaded(event);
            return;
        }

        if (data.type === 'CREATE_ORDER') {
            try {
                const orderId = await createPayPalOrder({
                    amount: this.amount > 0 ? this.amount : 10,
                    gatewayId: this._gatewayId || this.gatewayName,
                    currencyCode: this.currency,
                    orgId: this.orgId
                });
                this.postToPayPal({
                    type: 'ORDER_CREATED',
                    orderId: String(orderId),
                    orderID: String(orderId)
                });
            } catch (err) {
                console.error('>> [pciCardFields] PayPal Order Creation Failed:', err);
                this.postToPayPal({
                    type: 'PAYPAL_ERROR',
                    message: String(err.body?.message || err.message || 'Order creation failed')
                });
                if (this.paypalPendingPromise) {
                    this.paypalPendingPromise.reject(err);
                }
            }
        } else if (data.type === 'ON_APPROVE') {
            const approvedId = data.orderID || data.orderId;
            if (this.paypalPendingPromise) {
                this.paypalPendingPromise.resolve({
                    success: true,
                    token: approvedId,
                    gateway: 'Paypal',
                    cardType: data.cardType || '',
                    last4: data.last4 || '',
                    expMonth: data.expMonth || '',
                    expYear: data.expYear || '',
                    rawResult: data
                });
            }
        } else if (data.type === 'FIELDS_READY') {
            if (!this.cardName) {
                this._cardName = '';
                this.dispatchChange('Name_on_Card__c', this.cardName);
            }
        } else if (data.type === 'PAYPAL_ERROR') {
            console.error('>> [pciCardFields] PayPal Error Event:', data.message);
            if (this.paypalPendingPromise) {
                this.paypalPendingPromise.reject(new Error(data.message || 'PayPal error'));
            }
        }
    }

    // --------------------------------------------------------------------------
    // Input Handlers
    // --------------------------------------------------------------------------
    handleNameChange(event) {
        this._cardName = event.target.value;
        this.dispatchChange('Name_on_Card__c', this.cardName);
    }

    dispatchChange(field, value) {
        this.dispatchEvent(new CustomEvent('fieldchange', {
            detail: { field: field, value: value }
        }));
    }

    // --------------------------------------------------------------------------
    // Public API Methods (Exposed to Parent LWCs like record_Payment_Lwc)
    // --------------------------------------------------------------------------
    @api
    async processPayment() {
        if (this.isUsingSavedProfile) {
            const res = {
                success: true,
                isSavedProfile: true,
                token: this.selectedPaymentProfile,
                saveForFuture: false
            };
            return res;
        }

        if (this.isAuthorizeNet) {
            alert('Please complete the payment using the "Pay Now" button inside the secure Authorize.Net frame above.');
            return new Promise((resolve, reject) => {
                this.authNetPendingPromise = { resolve, reject };
            });
        }

        if (this.isPayPal) {
            return new Promise((resolve, reject) => {
                this.paypalPendingPromise = { resolve, reject };
                this.postToPayPal({
                    type: 'SUBMIT_PAYMENT',
                    amount: this.amount > 0 ? Number(this.amount) : 10,
                    saveForFuture: Boolean(this.saveForFuture)
                });
            });
        }

        if (this.isStripe) {
            if (!this.stripeInstance || !this.stripeCardElement) {
                throw new Error('Stripe is not fully initialized.');
            }
            const nameToPass = this.cardName || 'Cardholder';
            const result = await this.stripeInstance.createToken(this.stripeCardElement, { name: nameToPass });
            if (result.error) {
                console.error('>> [pciCardFields] Stripe Token Error:', result.error.message);
                throw new Error(result.error.message);
            }
            const cardObj = result.token?.card || {};
            const last4Val = cardObj.last4 || '';
            const expMonthVal = cardObj.exp_month ? String(cardObj.exp_month).padStart(2, '0') : '';
            const expYearVal = cardObj.exp_year ? String(cardObj.exp_year) : '';
            const brandVal = cardObj.brand || '';
            return {
                success: true,
                token: result.token.id,
                gateway: 'Stripe',
                cardType: brandVal,
                last4: last4Val,
                expMonth: expMonthVal,
                expYear: expYearVal,
                cardName: nameToPass
            };
        }

        // Standard Credit Card inputs (Cybersource, Authorize.Net, etc.)
        const stdLast4 = (this.cardNumber && this.cardNumber.length >= 4) ? this.cardNumber.slice(-4) : '';
        return {
            success: true,
            isStandardCard: true,
            cardName: this.cardName,
            cardNumber: this.cardNumber,
            last4: stdLast4,
            expMonth: this.expMonth,
            expYear: this.expYear,
            cvv: this.cvv,
            saveForFuture: this.saveForFuture
        };
    }

    @api
    getPaymentDetails() {
        return {
            selectedProfile: this.selectedPaymentProfile,
            isSavedProfile: this.isUsingSavedProfile,
            cardName: this.cardName,
            cardNumber: this.cardNumber,
            expMonth: this.expMonth,
            expYear: this.expYear,
            cvv: this.cvv,
            saveForFuture: this.saveForFuture
        };
    }

    @api
    async tokenize() {
        return await this.processPayment();
    }

    /*async initAuthorizeNetHosted() {
        this.isLoadingAuthNet = true;
        try {
            const isSandbox = this.resolvedGatewayName.toLowerCase().includes('sandbox') || this.resolvedGatewayName.toLowerCase().includes('test');
            this.authNetActionUrl = isSandbox ? 'https://test.authorize.net/payment/payment' : 'https://accept.authorize.net/payment/payment';
            
            this.hostedFormToken = await getHostedFormToken({
                amount: String(this.amount > 0 ? this.amount : 10),
                payGateId: this.resolvedGatewayId,
                accountId: this.accountId,
                billingJson: this.billingAddress ? JSON.stringify(this.billingAddress) : null,
                cardholderName: this.cardName || '',
                customerEmail: this.email || ''
            });

            if (this.hostedFormToken) {
                startTimer(() => {
                    const form = this.template.querySelector('[data-id="authNetForm"]');
                    if (form) {
                        form.submit();
                    }
                }, 100);
            } else {
                this.isLoadingAuthNet = false;
            }
            
        } catch (err) {
            console.error('>> [pciCardFields] AuthNet Hosted Error:', err);
            this.isLoadingAuthNet = false;
        }
    }*/

    handleAuthNetIframeLoaded() {
        if (this.hostedFormToken) {
            this.isLoadingAuthNet = false;
        }
    }

    handleAuthorizeNetMessage = (event) => {
        try {
            let data = event?.data;

            if (!data) {
                return;
            }
            if (!originMatches(event.origin, [...TRUSTED_FRAME_DOMAINS, ...AUTHORIZE_NET_DOMAINS])) {
                return;
            }
            if (typeof data === 'string') {

                try {
                    data = JSON.parse(data);
                } catch {

                    if (data.indexOf('action=') === 0) {

                        const params = {};

                        data.split('&').forEach(pair => {

                            const index = pair.indexOf('=');

                            if (index < 0) {
                                return;
                            }
                            const key = decodeURIComponent(pair.substring(0, index));
                            const value = decodeURIComponent(pair.substring(index + 1));
                            params[key] = value;
                        });

                        data = params;

                    } else {
                        console.warn('>> [pciCardFields] Unrecognized message.');
                        return;
                    }
                }
            }

            if (!data || typeof data !== 'object') {
                return;
            }


            if (data.action !== 'transactResponse' && data.action !== 'resizeWindow' && data.action !== 'cancel') {
                return;
            }

            if (data.action === 'resizeWindow') {
                return;
            }

            if (data.action === 'cancel') {
                console.warn('>> [pciCardFields] Authorize.Net payment cancelled.');
                return;
            }

            if (data.action === 'transactResponse') {
                let response = data.response;

                if (typeof response === 'string') {

                    try {
                        response = JSON.parse(response);
                    } catch {
                        console.error('[pciCardFields] Failed to parse response.');
                        return;
                    }
                }
                if (!response) {
                    console.error('[pciCardFields] Empty Authorize.Net response.');
                    return;
                }

                if (String(response.responseCode) === '1' && response.transId) {

                    const tokenData = {
                        success: true,
                        token: 'HOSTED|' + String(response.transId),
                        gateway: 'Authorize.Net',
                        saveForFuture: Boolean(this.saveForFuture),
                        transactionId: String(response.transId),
                        cardType: response.accountType || '',
                        last4: response.accountNumber ? String(response.accountNumber).slice(-4) : '',
                        rawResult: response
                    };

                    this.dispatchEvent(new CustomEvent('iframepaymentsuccess', { detail: tokenData }));

                    if (this.authNetPendingPromise) {

                        this.authNetPendingPromise.resolve(tokenData);
                        this.authNetPendingPromise = null;
                    }

                    return;
                }

                console.error('[pciCardFields] Authorize.Net transaction was not approved.');

                if (this.authNetPendingPromise) {
                    this.authNetPendingPromise.reject(new Error('Authorize.Net transaction was not approved.'));
                    this.authNetPendingPromise = null;
                }
                return;
            }
        } catch (error) {
            console.error('[pciCardFields] Authorize.Net message handler error:', error);
        }
    };
}