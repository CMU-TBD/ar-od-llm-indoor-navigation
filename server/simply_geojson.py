import json
import globals
import numpy as np
from math import radians, cos, sin, asin, acos, sqrt, pi


def add_node(results, node1, node2):
    if node1 not in results:
        results[node1] = list()
    if node2 not in results[node1]:
        results[node1].append(node2)


def add_nodes(results, node1, node2, link=None):
    add_node(results, node1, node2)
    add_node(results, node2, node1)
    if link:
        add_node(results, node1, link)
        add_node(results, node2, link)


def calculate_distance(node1, node2, r=6371):
    [lat1, lon1] = node1['geometry']['coordinates']
    [lat2, lon2] = node2['geometry']['coordinates']
    # Convert degrees to radians
    coordinates = lat1, lon1, lat2, lon2
    # radians(c) is same as c*pi/180
    phi1, lambda1, phi2, lambda2 = [radians(c) for c in coordinates]
    # Apply the haversine formula
    a = (np.square(sin((phi2 - phi1) / 2)) + cos(phi1) * cos(phi2) *
         np.square(sin((lambda2 - lambda1) / 2)))
    d = 2 * r * asin(np.sqrt(a))
    return d


def get_closest(node1, no_links, distances):
    closest = dict()
    for node2 in no_links.values():
        if (node1['_id'], node2['_id']) in distances:
            closest[node2['_id']] = distances[(node1['_id'], node2['_id'])]
        elif (node2['_id'], node1['_id']) in distances:
            closest[node2['_id']] = distances[(node2['_id'], node1['_id'])]
        else:
            for node3 in no_links.values():
                if node1['_id'] == node3['_id']:
                    continue
                dist = calculate_distance(node1, node3)
                distances[(node1['_id'], node3['_id'])] = dist
                closest[node3['_id']] = dist
    closest = {k: v for k, v in sorted(closest.items(), key=lambda item: item[1])}
    # return the 6 closest nodes
    return list(closest.keys())[:6]


def extract_nodes(file_path):
    with open(file_path) as json_file:
        data = json.load(json_file)["features"]

        # types = set([geo['_id'][:geo['_id'].rfind('_')] for geo in data])
        # print(types)  # {'EDITOR_poi', 'EDITOR_link', 'NavCogFP_poi', 'EDITOR_node'}

        types = {key: set() for key in ['EDITOR_poi', 'EDITOR_link', 'NavCogFP_poi', 'EDITOR_node']}
        for d in data:
            types[d['_id'][:d['_id'].rfind('_')]].update(set(d['properties']))
        print(*['{}: {}'.format(k, v) for k, v in types.items()], sep='\n')


        all = {geo['_id']: geo for geo in data}  #if not geo['_id'].startswith("EDITOR_link")
        links = [geo for geo in data if geo['_id'].startswith("EDITOR_link")]
        pois = [geo for geo in data if geo['_id'].startswith("EDITOR_poi")]
        navpois = [geo for geo in data if geo['_id'].startswith("NavCogFP_poi")]
        nodes = [geo for geo in data if geo['_id'].startswith("EDITOR_node")]
        no_links = {k: v for k, v in all.items() if not v['_id'].startswith('EDITOR_link')}
        results, distances = dict(), dict()

        for link in links:
            add_nodes(results, link['properties']['start_id'], link['properties']['end_id'], link=link['_id'])
        print('** Finished links')
        for poi in pois:
            for idx in range(1, 10):
                key = 'ent{}_node'.format(idx)
                if key not in poi['properties']:
                    if key == 'ent1_node':
                        closest = get_closest(all[poi['_id']], no_links, distances)
                        for c in closest:
                            add_nodes(results, poi['_id'], c)
                    break
                add_nodes(results, poi['properties'][key], poi['_id'])
        print('** Finished pois')
        for navpoi in navpois:
            closest = get_closest(all[navpoi['_id']], no_links, distances)
            for c in closest:
                add_nodes(results, navpoi['_id'], c)
        print('** Finished navpois')
        for idx, n in enumerate(no_links.values()):
            closest = get_closest(n, no_links, distances)
            for c in closest:
                add_nodes(results, n['_id'], c)
            if idx % 50 == 0:
                print('** node idx: ', idx)
        print('** Finished all closest')

        globals.save('data/simplified.json', results, indent=4, sort_keys=True)
        globals.save('data/reformatted_navcog.json', all, indent=4, sort_keys=True)


# extract_nodes("/Users/oscarr/Development/MapService-local-cmu/server_data/MapData.geojson")

nodes = globals.load('data/simplified.json')
test = ['EDITOR_node_1521069260808',
        'EDITOR_node_1495728472921',
        'EDITOR_node_1502547065679',
        'EDITOR_node_1502546977358',
        'EDITOR_node_1495814047305',
        'EDITOR_poi_1490135284541',
        'EDITOR_poi_1490195659034',
        'EDITOR_node_1495728416096',
        'EDITOR_poi_1521752104082',

        'NavCogFP_poi_1502489905345',
        'EDITOR_node_1496253019898',
        'EDITOR_node_1496253005867',
        'EDITOR_poi_1496253001760',
        'EDITOR_node_1496695133995',
        'NavCogFP_poi_1502489918257',
        'EDITOR_node_1496253027343',
        'EDITOR_node_1496253007429',
        'EDITOR_poi_1496253000329',
        '']


# while True:
#     node = input('enter node id ("exit" to stop): ')
#     if node == 'exit':
#         break
#     options = nodes[node]
#     print('options: ', options)

# previous = ''
# while test:
#     if not previous:
#         previous = test.pop(0)
#         continue
#     node = test.pop(0)
#     if node in nodes[previous]:
#         print('node {} is correct'.format(node))
#         previous = node
#     else:
#         print('node {} is incorrect'.format(node))
#         quit()



markers = globals.load('data/reformatted_navcog.json')
simplified = globals.load('data/simplified.json')
scenario_WF4_nodes = globals.load('data/wayfinding.json')
markers_sorted = [m['_id'] for m in scenario_WF4_nodes]
print(*markers_sorted, sep='\n')
print()



def extract_info(markers, node, marker_id, key):
    properties = markers[marker_id]['properties']
    if key in properties and properties[key] != 99:
        if key in node['properties']:
            if node['properties'][key] != properties[key] and node['properties'][key] != 99:
                raise Exception('incorrect {}'.format(key))
            elif node['properties'][key] == 99:
                node['properties'][key] = properties[key]
        else:
            node['properties'][key] = properties[key]


def get_categories(markers, node, key):
    if not key.startswith('EDITOR_node'):
        properties = markers[key]['properties']
        keys = ['hulop_major_category', 'hulop_minor_category', 'hulop_sub_category', 'name_en', 'hulop_building', "floor"]
        for k in keys:
            if k in properties and (k not in node['properties'] or str(properties[k]) not in str(node['properties'][k])):
                node['properties'][k] = str(properties[k])


for k, v in simplified.items():
    node = markers[k]
    if k == 'EDITOR_node_1496253019898':
        print()
    for v1 in v:
        # if v1.startswith('NavCogFP_poi'):
        #     get_categories(markers, node, v1)
        if v1.startswith('EDITOR_poi'):
            extract_info(markers, node, v1, 'toilet')
            extract_info(markers, node, v1, 'sex')
            pass
        if v1.startswith('EDITOR_link'):
            extract_info(markers, node, v1, 'elevator')
        get_categories(markers, node, v1)
    simplified[k] = [n for n in v if not n.startswith('EDITOR_link')]


globals.save('data/recommendations.json', simplified)
globals.save('data/markers.json', markers)

while True:
    node = input('enter node id ("exit" to stop): ')
    if node == 'exit':
        break
    options = simplified[node]
    if len(scenario_WF4_nodes) == 0 or markers[node] != scenario_WF4_nodes[-1]:
        scenario_WF4_nodes.append(markers[node])
    print('options: ', options)
globals.save('data/wayfinding.json', scenario_WF4_nodes)
