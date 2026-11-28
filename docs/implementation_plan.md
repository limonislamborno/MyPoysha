# Loan Management Implementation Plan

## What I Understood

From your description, here is how the loan system should work:

1. **Borrowing (Loan Taken):**
   - Action: Someone gives you a loan (or you take a loan).
   - Effect: It increases your balance and shows up in the Income section as "Loan Taken".

2. **Lending (Loan Given):**
   - Action: You give a loan to someone.
   - Effect: It decreases your balance and shows up in the Expense section as "Loan Given".

3. **Repayment (The Missing Piece):**
   - You need a way to easily record when a loan is repaid.
   - Action: Clicking on a loan item in the Loan screen should open a **Repayment Form**.
   - **Form Details:** The form will clearly show:
     - **Total Loan Amount** (কত মোট)
     - **Already Paid Amount** (কত দিলাম/পেলাম)
     - **Remaining Due** (কত বাকি)
   - Effect: When you enter the repayment amount and submit, it updates the loan's paid amount.
   - **Transaction Update:** As you correctly mentioned, repaying a loan you took is an expense. The system will automatically add this repayment to your **Expense** section. Similarly, when someone repays a loan they took from you, it will be added to your **Income** section. This keeps your main balance 100% accurate.

## Good News

I have reviewed your backend code (`LoanService.java`). **The automatic balance and income/expense logic is ALREADY implemented in the backend!** 
Whenever you create a loan, the backend automatically creates a `Transaction` of type `income` (for borrowed) or `expense` (for lent). The frontend `transactions_screen.dart` is also ready to show these icons.

## Proposed Changes (What I will build next)

The main thing missing is the **frontend UI for Repayment**. Here is what I will do:

### Frontend
#### [NEW] `lib/widgets/repay_loan_sheet.dart`
- Create a new bottom sheet form that allows the user to enter a repayment amount for a specific loan. It will automatically cap the max amount to the remaining due.

#### [MODIFY] `lib/screens/dashboard/loans_screen.dart`
- Make the loan cards clickable. When tapped, it will open the `repay_loan_sheet.dart`.

#### [MODIFY] `lib/services/api_service.dart` & `lib/providers/dashboard_provider.dart`
- Add the API call to hit your existing backend endpoint: `POST /api/loans/{id}/payments`.
- Update the provider so that when a repayment is successful, it refreshes the dashboard, transactions, and loans list automatically.

## Open Questions
- Does this plan perfectly match your needs?
- Do you want the repayment form to only take the "Amount", or should it also take a "Date" and "Note" for the repayment? (By default, I will include Amount and Date).

**Please approve this plan by clicking "Proceed" if you are satisfied, or let me know if you want any changes.**
