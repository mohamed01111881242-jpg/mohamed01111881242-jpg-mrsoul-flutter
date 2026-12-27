# Customer-direct payment and platform receivables

## Binding business rule

Mawaedak Pharma is a booking, coordination, and accounting platform. It does not collect customer payments, hold customer funds, or receive the full consultation, medicine, or delivery amount on behalf of providers.

### Customer payments

- Consultation: the patient pays the doctor/clinic directly.
- Medicines: the patient pays each pharmacy directly for the items that pharmacy supplies.
- Delivery: the patient pays the courier directly in cash under the current cash-delivery flow.
- The platform does not record any of these gross customer payments as platform cash revenue.

### Platform revenue and receivables

- Clinics/doctors and pharmacies owe the platform the configured commission for completed/fulfilled services.
- The courier owes the platform only the configured platform share of the delivery fee after collecting the delivery cash directly from the customer.
- These obligations are recorded in the relevant provider commission account or courier ledger.
- Admin settlement screens record only money actually received by the platform from the provider/courier, with reference and timestamp.
- A commission or platform share is a receivable until settled; it must not be represented as already collected.
- Provider/courier shares are not platform revenue and are not amounts payable by the platform when the provider/courier already collected and retained them directly.

## Existing implementation anchors

- `commission_settings.collection_enabled` is constrained to false.
- `commission_ledger` records fixed platform commissions for completed clinic bookings and delivered pharmacy quotes.
- `partner_commission_receipts` records separate provider-to-platform settlements.
- `partner_get_my_commission_account` exposes a provider's own pending, approved, and settled commission totals.
- `courier_complete_delivery` requires confirmation that the courier collected cash from the customer, then records the courier share and the platform receivable separately in `courier_ledger`.
- Admin partner and courier settlement screens describe these direct-payment and separate-settlement rules.

## Accounting presentation

Use separate labels and balances:
1. Customer-to-provider/courier collection: external direct payment, not platform cash.
2. Platform receivable: amount owed to platform by a provider/courier.
3. Platform settlement received: only amounts actually received by platform and recorded by an authorized admin.
4. Provider/courier retained share: money they collected and keep; never show as platform payable.

Do not add customer checkout, platform payment capture, escrow, split settlement, or a platform-held customer balance unless the business owner explicitly changes this rule.

## Scope and limitations

This is the current product/business rule and implementation reference. It does not constitute a legal or tax opinion. Any change to commission rates, partner agreements, cash receipts, invoicing, or local compliance must be reviewed before production launch.
