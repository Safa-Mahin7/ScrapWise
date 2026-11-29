# Household dashboard

The Ballari map uses OpenStreetMap tiles. Pin a doorstep on the map or use device location, then choose a locality from the FastAPI list. If the locality endpoint is offline, the app uses the reference points bundled from the same backend catalog. The pin and selected locality carry into booking.

Household requests and transactions use the account-scoped FastAPI routes. Confirm and dispute send the household identity required by the existing contract. The dispute route records the disputed status. The pickup API accepts an optional notes field, so the pickup address and collector instructions share that field.

Manual collector selection requires a household collector directory and assignment flow. The app displays assignment and transaction status as the backend records them. Live collector location, verified material rates, AI assessment and assessment history are currently unavailable.

Web device location requires HTTPS or localhost and browser permission. Android prompts for foreground location. Map browsing and manual pin placement work independently of location permission.
