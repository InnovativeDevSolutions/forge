// Timesheet: a player's engine rating is their unpaid pay. Kill rating
// from the engine and contract rewards add to the bank's `earnings`
// field; the player's rating always mirrors it; "Submit timesheet" in
// the bank pays it into the bank balance and sets the rating back to 0.
// A mission can override any value with its own CfgForgeTimesheet class.
class CfgForgeTimesheet {
    // Dollars paid per point of engine kill rating.
    payPerRating = 1;
    // Share of a finished contract's funds paid on top of them to the
    // timesheets of the players who took part, split evenly.
    contractShare = 0.1;
    // Largest single rating change the server accepts from a client.
    maxRatingPerEvent = 2000;
};
