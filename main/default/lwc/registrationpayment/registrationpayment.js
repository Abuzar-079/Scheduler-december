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

    // Card options and fields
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
    registrationCurrency = 'USD';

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
                this.cardTypes = cardDetails.cardTypes || [];
                this.expiryMonthOptions = cardDetails.expiryMonth || [];
                this.expiryYearOptions = cardDetails.expiryYear || [];

                if (this.paymentGateway.length > 0) {
                    this.selectedGateway = this.paymentGateway[0].value;
                }
                if (registration) {
                    const reg = registration.registration;
                    this.registrationName = reg.Name;
                    this.email = reg.Customer_Email__c || '';
                    this.registrationCurrency = registration.currencyIsCode || this.registrationCurrency;
                    this.cardHolderName = [
                        reg.Customer_Name__c,
                        reg.Customer_Lastname__c
                    ]
                        .filter(Boolean)
                        .join(' ');
                    this.childRegistrationCount = (reg.Registrations_SCH__r || []).length;
                    // Worked out by the server, which refuses any other amount.
                    this.amount = registration.amountDue || 0;
                }
            })
            .catch((error) => {
                this.showError(this.reduceError(error));
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    handlePaymentGateway(event) {
        this.selectedGateway = event.detail.value;
    }

    // Card handlers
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
        this.dispatchEvent(new CustomEvent('cancel'));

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

    validatePayment() {
        if (!this.selectedGateway) return 'Select a payment gateway';
        if (!this.cardHolderName) return "Enter the card holder's name";
        if (!this.cardNumber) return 'Enter the card number';
        if (!this.cardType) return 'Select a card type';
        if (!this.expiryMonth || !this.expiryYear) return 'Enter the card expiry date';
        if (!this.cvv) return 'Enter the CVV';
        if (!this.amount) return 'There is nothing to pay for this registration';
        return '';
    }

    async handlePay() {
        const validationError = this.validatePayment();
        if (validationError) {
            this.showError(validationError);
            return;
        }

        this.isLoading = true;
        this.paymentError = '';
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
                email: this.email,
                addressLine1: this.addressLine1,
                city: this.city,
                state: this.state,
                zip: this.zip,
                country: this.country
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
            this.amount = 0;
            this.dispatchEvent(
                new ShowToastEvent({ title: 'Success', message: result, variant: 'success' })
            );
            this.dispatchEvent(new CustomEvent('paymentsuccess', { detail: { message: result } }));
        } else {
            this.showError(result);
        }
    }

    // The message stays until the next payment attempt, so that the user has time to read it.
    showError(message) {
        this.paymentError = message;
    }

    reduceError(error) {
        if (error && error.body && error.body.message) return error.body.message;
        return error && error.message ? error.message : 'Unknown error';
    }
}