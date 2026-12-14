import { LightningElement, api, track } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import getGatewayConfiguration from '@salesforce/apex/RegistrationPaymentController.getGatewayConfiguration';
import createPayPalOrder from '@salesforce/apex/RegistrationPaymentController.createPayPalOrder';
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
    
    _lastTokenizedName = '';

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
        if (this._accountId !== val) {
            this._accountId = val;
            this.fetchProfiles();
        }
    }

    @api
    get customer() {
        return this._accountId;
    }
    set customer(val) {
        this.accountId = val;
    }

    @api
    get gatewayId() {
        return this._gatewayId;
    }
    set gatewayId(val) {
        if (this._gatewayId !== val) {
            this._gatewayId = val;
            this.resetGatewayState();
            this.fetchGatewayDetails();
            this.fetchProfiles();
        }
    }

    @api
    get payGate() {
        return this._gatewayId;
    }
    set payGate(val) {
        this.gatewayId = val;
    }

    @api gatewayName = '';
    @api publishableKey = '';
    @api orgId;
    @api amount = 0;
    @api currency = '';
    @api saveForFuture = false;
    @api disabled = false;

    @api selectedPaymentProfile = '';
    @api paymentProfileOptions = [];

    @api cardName = '';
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
            } catch (e) {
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
        console.log('>> [pciCardFields] Fetching gateway details for:', queryId);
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
                console.log(`>> [pciCardFields] Gateway resolved: Name=${this.resolvedGatewayName}, Type=${this.resolvedGatewayType}, ID=${this.resolvedGatewayId}`);

                if (this.isStripe && this.isNotUsingSavedProfile) {
                    setTimeout(() => {
                        this.initStripeElements();
                    }, 100);
                } else if (this.isPayPal && this.isNotUsingSavedProfile) {
                    setTimeout(() => {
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
            this.paymentProfileOptions = [{ label: 'New Card', value: 'New Card' }];
            return;
        }
        try {
            console.log('>> [pciCardFields] Fetching payment profiles for accountId:', this._accountId, 'gatewayId:', this._gatewayId);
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
            this.paymentProfileOptions = options;
            this.selectedPaymentProfile = 'New Card';
            console.log('>> [pciCardFields] Loaded payment profiles count:', options.length - 1);
        } catch (err) {
            console.warn('>> [pciCardFields] Notice fetching payment profiles:', err);
            this.paymentProfileOptions = [{ label: 'New Card', value: 'New Card' }];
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
        this.selectedPaymentProfile = event.target.value;
        this.dispatchEvent(new CustomEvent('profilechange', {
            detail: { value: this.selectedPaymentProfile }
        }));
    }

    handleSaveCardToggle(event) {
        this.saveForFuture = event.target.checked;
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
                    } catch (e) {
                        // ignore
                    }
                    this.stripeCardElement = null;
                }

                setTimeout(() => {
                    const container = this.template.querySelector('.stripe-element-wrapper');
                    if (container) {
                        container.innerHTML = '';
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
                        console.log('>> [pciCardFields] Stripe Elements mounted successfully.');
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

    getPayPalTargetWindow() {
        const iframe = this.template.querySelector('iframe.paypal-iframe');
        if (iframe && iframe.contentWindow) {
            return iframe.contentWindow;
        }
        return this.paypalIframeWindow;
    }

    postToPayPal(payload) {
        const targetWindow = this.getPayPalTargetWindow();
        if (!targetWindow) {
            console.warn('>> [pciCardFields] Cannot post message: PayPal target window not found.');
            return;
        }
        try {
            const cleanData = JSON.parse(JSON.stringify(payload));
            targetWindow.postMessage(cleanData, '*');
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
                console.log('>> [pciCardFields] Initializing PayPal iframe with Client ID:', clientId, 'Currency:', this.currency, 'Country:', this.countryCode);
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
            setTimeout(() => {
                try { iframe.focus(); } catch (e) {}
            }, 0);
        }
    }

    async handlePayPalMessage(event) {
        let data = event.data;
        if (!data || typeof data !== 'object') return;
        // if (!data) return;

      
        // if (typeof data === 'string') {
        //     try {
        //         data = JSON.parse(data);
        //     } catch (e) {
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
            console.log('>> [pciCardFields] Received VF_READY signal from PayPal iframe.');
            this.handleIframeLoaded(event);
            return;
        }

        if (data.type === 'CREATE_ORDER') {
            console.log('>> [pciCardFields] Received CREATE_ORDER request from iframe. Requesting order creation from Apex...');
            try {
                const orderId = await createPayPalOrder({
                    amount: this.amount > 0 ? this.amount : 10,
                    gatewayId: this._gatewayId || this.gatewayName,
                    currencyCode: this.currency,
                    orgId: this.orgId
                });
                console.log('>> [pciCardFields] PayPal Order created successfully. Order ID:', orderId);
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
            console.log('>> [pciCardFields] FULL PayPal ON_APPROVE Result Payload:', JSON.stringify(data));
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
            console.log('>> [pciCardFields] PayPal Hosted Fields ready.');
            if (!this.cardName) {
                this.cardName = '';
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
        this.cardName = event.target.value;
        this.dispatchChange('Name_on_Card__c', this.cardName);
    }

    handleNameBlur(event) {
        if (this.isAuthorizeNet && this.isNotUsingSavedProfile) {
            if (this.cardName !== this._lastTokenizedName) {
                //this.initAuthorizeNetHosted();
            }
        }
    }

    handleCardTypeChange(event) {
        this.cardType = event.target.value;
        this.dispatchChange('CardType__c', this.cardType);
    }

    handleCardNumberChange(event) {
        this.cardNumber = event.target.value;
        this.dispatchChange('Card_Number__c', this.cardNumber);
    }

    handleMonthChange(event) {
        this.expMonth = event.target.value;
        this.dispatchChange('Card_Expiration_Month__c', this.expMonth);
    }

    handleYearChange(event) {
        this.expYear = event.target.value;
        this.dispatchChange('Card_Expiration_Year__c', this.expYear);
    }

    handleCvvChange(event) {
        this.cvv = event.target.value;
        this.dispatchEvent(new CustomEvent('cvvchange', { detail: { value: this.cvv } }));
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
        console.log('>> [pciCardFields] processPayment called. Gateway:', this.activeGatewayName);
        if (this.isUsingSavedProfile) {
            const res = {
                success: true,
                isSavedProfile: true,
                token: this.selectedPaymentProfile,
                saveForFuture: false
            };
            console.log('>> [pciCardFields] processPayment: Using Saved Profile ->', JSON.stringify(res));
            return res;
        }

        if (this.isAuthorizeNet) {
            alert('Please complete the payment using the "Pay Now" button inside the secure Authorize.Net frame above.');
            return new Promise((resolve, reject) => {
                this.authNetPendingPromise = { resolve, reject };
            });
        }

        if (this.isPayPal) {
            console.log('>> [pciCardFields] Triggering PayPal submission via iframe postMessage...');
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
            console.log('>> [pciCardFields] Triggering Stripe Elements tokenization...');
            if (!this.stripeInstance || !this.stripeCardElement) {
                throw new Error('Stripe is not fully initialized.');
            }
            const nameToPass = this.cardName || 'Cardholder';
            const result = await this.stripeInstance.createToken(this.stripeCardElement, { name: nameToPass });
            console.log('>> [pciCardFields] FULL Stripe createToken Result:', JSON.stringify(result));
            if (result.error) {
                console.error('>> [pciCardFields] Stripe Token Error:', result.error.message);
                throw new Error(result.error.message);
            }
            const cardObj = result.token?.card || {};
            const last4Val = cardObj.last4 || '';
            const expMonthVal = cardObj.exp_month ? String(cardObj.exp_month).padStart(2, '0') : '';
            const expYearVal = cardObj.exp_year ? String(cardObj.exp_year) : '';
            const brandVal = cardObj.brand || '';
            console.log('>> [pciCardFields] Stripe Token Details Received:', {
                tokenId: result.token?.id,
                brand: brandVal,
                last4: last4Val,
                expMonth: expMonthVal,
                expYear: expYearVal,
                cardholder: nameToPass,
                saveForFuture: this.saveForFuture
            });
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
        console.log('inside pci');
        return await this.processPayment();
    }

    /*async initAuthorizeNetHosted() {
        this.isLoadingAuthNet = true;
        this._lastTokenizedName = this.cardName;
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
                setTimeout(() => {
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
            console.log('[pciCardFields] MESSAGE RECEIVED:', event?.origin, event?.data);
            let data = event?.data;

            if (!data) {
                return;
            }
            if (typeof data === 'string') {

                try {
                    data = JSON.parse(data);
                } catch (e) {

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
                        console.warn('>> [pciCardFields] Unrecognized message:', data);
                        return;
                    }
                }
            }

            if (!data || typeof data !== 'object') {
                return;
            }

            console.log('[pciCardFields] Parsed message:', JSON.stringify(data));

            if (data.action !== 'transactResponse' && data.action !== 'resizeWindow' && data.action !== 'cancel') {
                return;
            }

            if (data.action === 'resizeWindow') {
                console.log('>> [pciCardFields] Authorize.Net resizeWindow:', JSON.stringify(data));
                return;
            }

            if (data.action === 'cancel') {
                console.warn('>> [pciCardFields] Authorize.Net payment cancelled.');
                return;
            }

            if (data.action === 'transactResponse') {
                console.log('[pciCardFields] TRANSACT RESPONSE RECEIVED');
                let response = data.response;

                if (typeof response === 'string') {

                    try {
                        response = JSON.parse(response);
                    } catch (e) {
                        console.error('[pciCardFields] Failed to parse response:', response);
                        return;
                    }
                }
                console.log('[pciCardFields] Authorize.Net transaction response:', JSON.stringify(response));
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

                    console.log('[pciCardFields] Dispatching iframepaymentsuccess:', JSON.stringify(tokenData));
                    this.dispatchEvent(new CustomEvent('iframepaymentsuccess',
                        {
                            detail: tokenData,
                            bubbles: true,
                            composed: true
                        }
                    )
                    );

                    if (this.authNetPendingPromise) {

                        this.authNetPendingPromise.resolve(tokenData);
                        this.authNetPendingPromise = null;
                    }

                    return;
                }

                console.error('[pciCardFields] Authorize.Net transaction was not approved:', JSON.stringify(response));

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