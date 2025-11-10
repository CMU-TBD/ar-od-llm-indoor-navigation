import requests
import time

# source: https://api-doc.transitapp.com/

# Transit API endpoint URL
# transit_api_url = "https://external.transitapp.com/v3/public/nearby_stops"
transit_api_url = "https://external.transitapp.com/v3/public/stop_departures"

# Headers (if required by the API)
headers = {
    "apiKey": "YOUR_API_KEY",  # Replace YOUR_API_KEY with your actual API key
    "Content-Type": "application/json"
}

# Query parameters
params = {
    # "lat": "40.44431881648561",
    # "lon": "-79.9488237663839",
    # "max_distance": "20"
    "global_stop_id": "PAAC:66024",
    "remove_cancelled": True,
    # "time": int(time.time())
    # Add any other necessary parameters here
}


def fetch_buses_real_time():
    global params

    params['time'] = int(time.time())
    response = requests.get(transit_api_url, headers=headers, params=params)

    # Check if the request was successful (status code 200)
    if response.status_code == 200:
        # Process the response data (response.json())
        current_time = int(time.time())
        data = response.json()
        data = data.get("route_departures", dict())
        buses = dict()
        for rd in data:
            it = rd['itineraries'][0]['schedule_items'][0]
            if it["is_real_time"] and it["departure_time"] <= current_time+(60*30):  # 30 minutes window
                buses[rd['real_time_route_id']] = it["departure_time"]
        print('Buses:', buses)
        return buses
    else:
        print("Error:", response.status_code)
    return dict()
    # return {'61D': int(time.time())}
