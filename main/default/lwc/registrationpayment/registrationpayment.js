import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import fetchInitialCardDetails from '@salesforce/apex/RegistrationPaymentController.fetchInitialCardDetails';
import getRegistrationForPayment from '@salesforce/apex/RegistrationPaymentController.getRegistrationForPayment';
import createCardPayment from '@salesforce/apex/RegistrationPaymentController.createCardPayment';

export default class RegistrationPayment extends NavigationMixin(LightningElement) {
    @api registrationId;
    @api recordId;

    registrationName = '';
    isLoading = false;
    paymentError = '';

    paymentGateway = [];
    selectedGateway = '';
    selectedGatewayLabel = '';

    // Chase-only options/fields
    cardTypes = [];
    expiryMonthOptions = [];
    expiryYearOptions = [];
    cardNumber = '';
    cardType = '';
    expiryMonth = '';
    expiryYear = '';
    cvv = '';

    // Common fields
    cardHolderName = '';
    amount = 0;
    childRegistrationCount = 0;
    email = '';
    addressLine1 = '';
    city = '';
    state = '';
    zip = '';
    country = '';
    registrationCurrency='';

    get effectiveRegistrationId() {
        return this.registrationId || this.recordId;
    }

    get registrationDisplayName() {
        return this.registrationName || 'Registration details';
    }

    get attendeeCount() {
        return 1 + this.childRegistrationCount;
    }

    connectedCallback() {
        this.isLoading = true;
        Promise.all([
            fetchInitialCardDetails(),
            this.effectiveRegistrationId
                ? getRegistrationForPayment({ registrationId: this.effectiveRegistrationId })
                : Promise.resolve(null)
        ])
            .then(([cardDetails, registration]) => {
                this.paymentGateway = cardDetails.paymentGateways || [];
                this.cardTypes = cardDetails.CardTypes || [];
                this.expiryMonthOptions = cardDetails.ExpiryMonth || [];
                this.expiryYearOptions = cardDetails.ExpiryYear || [];

                if (this.paymentGateway.length > 0) {
                    this.selectedGateway = this.paymentGateway[0].value;
                    this.selectedGatewayLabel = this.paymentGateway[0].label || '';
                }                
                if (registration) {                    
                    const reg = registration.registration;
                    console.log('Currency from registration: ', registration.currencyIsCode);
                    this.registrationName = reg.Name;
                    this.email = reg.Customer_Email__c || '';
                    this.registrationCurrency = registration.currencyIsCode || '';
                    this.cardHolderName = [
                        reg.Customer_Name__c,
                        reg.Customer_Lastname__c
                    ]
                        .filter(Boolean)
                        .join(' ');
                    if (reg.Event__r && reg.Event__r.Entry_Fee__c) {
                        const entryFee = reg.Event__r.Entry_Fee__c;
                        const childRegistrations = reg.Registrations_SCH__r || [];
                        const childCount = childRegistrations.length;
                        this.childRegistrationCount = childCount;
                        this.amount = (1 + childCount) * entryFee;
                    }
                }
            })
            .catch((error) => {
                this.showError(this.reduceError(error));
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    // --------------------------------------------------------------
    // Gateway type detection - drives which capture UI renders
    // --------------------------------------------------------------
    get gatewayLabelLower() {
        return (this.selectedGatewayLabel || this.selectedGateway || '').toLowerCase();
    }
    get isStripe() {
        return this.gatewayLabelLower.includes('stripe');
    }
    get isPayPal() {
        return this.gatewayLabelLower.includes('paypal');
    }
    get isAuthorizeNet() {
        return this.gatewayLabelLower.includes('authorize');
    }
    get isChase() {
        return !!this.selectedGateway && !this.isStripe && !this.isPayPal;// && !this.isAuthorizeNet;
    }

    handlePaymentGateway(event) {
        this.selectedGateway = event.detail.value;
        const opt = (this.paymentGateway || []).find((o) => o.value === this.selectedGateway);
        this.selectedGatewayLabel = opt ? opt.label : '';
    }

    // Chase-only handlers (unchanged)
    handleCardNumber(event) {
        this.cardNumber = (event.target.value || '').replace(/\D/g, '');
    }
    handleCardType(event) {
        this.cardType = event.detail.value;
    }
    handleExpiryMonth(event) {
        this.expiryMonth = event.detail.value;
    }
    handleExpiryYear(event) {
        this.expiryYear = event.detail.value;
    }
    handleCvv(event) {
        this.cvv = event.target.value;
    }

    // Common handlers
    handleCardHolderName(event) {
        this.cardHolderName = event.target.value;
    }
    handleAmount(event) {
        this.amount = parseFloat(event.target.value || 0);
    }
    handleEmail(event) {
        this.email = event.target.value;
    }
    handleAddressLine1(event) {
        this.addressLine1 = event.target.value;
    }
    handleCity(event) {
        this.city = event.target.value;
    }
    handleState(event) {
        this.state = event.target.value;
    }
    handleZip(event) {
        this.zip = event.target.value;
    }
    handleCountry(event) {
        this.country = event.target.value;
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('cancel', { bubbles: true, composed: true }));

        // Lightning record pages provide recordId automatically. Return to the
        // registration record so this standalone component behaves as a page.
        if (this.recordId) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: this.recordId,
                    actionName: 'view'
                }
            });
        }
    }

    validateChase() {
        if (!this.selectedGateway) return 'Select a payment gateway';
        if (!this.cardHolderName) return "Enter the card holder's name";
        if (!this.cardNumber) return 'Enter the card number';
        if (!this.cardType) return 'Select a card type';
        if (!this.expiryMonth || !this.expiryYear) return 'Enter the card expiry date';
        if (!this.cvv) return 'Enter the CVV';
        if (!this.amount || this.amount <= 0) return 'Payment amount must be greater than zero';
        return '';
    }

    validateGateway() {
        if (!this.selectedGateway) return 'Select a payment gateway';
        if (!this.cardHolderName) return "Enter the card holder's name";
        if (!this.amount || this.amount <= 0) return 'Payment amount must be greater than zero';
        return '';
    }

    async handlePay() {
        if (this.isChase) {
            await this.handleChasePay();
        } else {
            await this.handleTokenizedPay();
        }
    }

    // Existing Chase flow - raw card fields straight to Apex (unchanged)
    async handleChasePay() {
        const validationError = this.validateChase();
        if (validationError) {
            this.showError(validationError);
            return;
        }

        this.isLoading = true;
        this.paymentError = '';
        console.log('Inside handleChasePay');
        try {
            const reqObj = {
                registrationId: this.effectiveRegistrationId,
                selectedGateway: this.selectedGateway,
                cardHolderName: this.cardHolderName,
                cardNumber: this.cardNumber,
                cardType: this.cardType,
                expiryMonth: this.expiryMonth,
                expiryYear: this.expiryYear,
                cvv: this.cvv,
                amount: this.amount,
                //curr: 'USD',
                curr: this.registrationCurrency,
                email: this.email,
                addressLine1: this.addressLine1,
                city: this.city,
                state: this.state,
                zip: this.zip,
                country: this.country
            };
            const result = await createCardPayment({ reqJSON: JSON.stringify(reqObj) });
            console.log('Result from createCardPayment: ', JSON.stringify(result));
            this.handlePayResult(result);
        } catch (error) {
            this.showError(this.reduceError(error));
            console.log('Error in handleChasePay: ', error);
        } finally {
            this.isLoading = false;
        }
    }

    // New flow for Stripe / PayPal / Authorize.Net - tokenize via c-pci-card-fields, then post the token
    async handleTokenizedPay() {
        console.log('Inside handleTokenizedPay');
        const validationError = this.validateGateway();
        if (validationError) {
            this.showError(validationError);
            return;
        }

        this.isLoading = true;
        this.paymentError = '';

        try {
            console.log('Inside try');
            const pciField = this.template.querySelector('c-pci-card-fields-sch');//c-pci-card-fields
            console.log('after queryselector');
            //const tokenResult = await pciField.processPayment();
            const tokenResult = await pciField.tokenize();
            console.log('after tokensize');
            console.log('>> [record_Payment_Lwc] Received Token Result from c-pci-card-fields:', JSON.stringify(tokenResult));
                    if (!tokenResult || tokenResult.success === false) {
                        this.showError(tokenResult.error);
                         console.log('tokenResult.error: '+ tokenResult.error);
                        //this.dispatchEvent(new ShowToastEvent({ title: 'Error', message: tokenRes?.error || 'Payment Submission Failed', variant: 'error' }));
                        this.isLoading = false;
                        return;
                    }
              console.log('after tokenResult error');
              console.log('>> [record_Payment_Lwc] Tokenization successful. Token: ' + tokenResult.token);              
            const reqObj = {
                registrationId: this.effectiveRegistrationId,
                selectedGateway: this.selectedGateway,
                cardHolderName: this.cardHolderName,
                amount: this.amount,
                curr: this.registrationCurrency,
                //curr: 'USD',
                email: this.email,
                addressLine1: this.addressLine1,
                city: this.city,
                state: this.state,
                zip: this.zip,
                country: this.country,
                // New: token-based fields instead of raw card data
                paymentToken: tokenResult.token,
                cardType: tokenResult.cardType,
                last4: tokenResult.last4,
                expiryMonth: tokenResult.expMonth,
                expiryYear: tokenResult.expYear
            };
            const result = await createCardPayment({ reqJSON: JSON.stringify(reqObj) });
            this.handlePayResult(result);
        } catch (error) {
            this.showError(this.reduceError(error));
        } finally {
            this.isLoading = false;
        }
    }

    handlePayResult(result) {
        if (result && result.includes('Payment Created')) {
            this.dispatchEvent(
                new ShowToastEvent({ title: 'Success', message: result, variant: 'success' })
            );
            this.dispatchEvent(new CustomEvent('paymentsuccess', { detail: { message: result } }));
        } else {
            this.showError(result);
        }
    }

    showError(message) {
        this.paymentError = message;
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => {
            this.paymentError = '';
        }, 6000);
    }

    reduceError(error) {
        if (error && error.body && error.body.message) return error.body.message;
        return error && error.message ? error.message : 'Unknown error';
    }
}