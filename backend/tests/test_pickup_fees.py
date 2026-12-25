"""Pure fee rules. These tests require no MongoDB connection."""
import unittest
from unittest.mock import patch
from fastapi import HTTPException

from backend.app.services.pickup_fees import booking_payment_config, gross_value, payout_preview, schedule


class PickupFeeTests(unittest.TestCase):
    def test_hosted_unconfigured_booking_is_blocked(self):
        with patch.dict("os.environ", {"SCRAPWISE_BOOKING_PAYMENT_MODE": "disabled"}):
            with self.assertRaises(HTTPException) as error:
                booking_payment_config()
            self.assertEqual(error.exception.status_code, 503)

    def test_legacy_trader_configuration_does_not_set_household_fees(self):
        self.assertEqual(schedule({"config_version": 7, "fee_amount": 20}),
                         {"household": 50, "society": 500, "config_version": 7})

    def test_new_rates_are_independent(self):
        prices = schedule({"fee_payer": "household", "fee_amount": 0.75,
                           "society_fee_amount": 4.15, "config_version": 2})
        self.assertEqual((prices["household"], prices["society"]), (75, 415))

    def test_gross_rounds_once_to_paise(self):
        material = {"actual_weight_kg": 0.125, "agreed_rate_per_kg": 0.04}
        self.assertEqual(gross_value([material]), 0.01)
        self.assertEqual(gross_value([material, material]), 0.01)

    def test_no_quote_or_unassigned_means_no_deduction(self):
        for pickup in [{}, {"assigned_trader_id": "t"}, {"accepted_fee_paise": 50}]:
            self.assertEqual(payout_preview(100, pickup)["household_payout"], 100)

    def test_separate_booking_never_deducts_from_scrap(self):
        for mode in ["manual", "demo"]:
            for amount in [0, .50, 50]:
                result = payout_preview(amount, {"fee_collection_mode": mode,
                    "accepted_fee_paise": 50, "assigned_trader_id": "t"})
                self.assertEqual(result["convenience_fee"], 0)
                self.assertEqual(result["household_payout"], amount)

    def test_low_value_waiver_and_conservation(self):
        for kind, quote in [("household", 50), ("society", 500)]:
            pickup = {"assigned_trader_id": "t", "booking_type": kind, "accepted_fee_paise": quote}
            for gross in [0, 1, quote - 1, quote, quote + 1, 30000]:
                amounts = payout_preview(gross / 100, pickup)
                fee = quote if gross > quote else 0
                self.assertEqual(amounts["convenience_fee"], fee / 100)
                self.assertEqual(amounts["household_payout"], (gross - fee) / 100)
