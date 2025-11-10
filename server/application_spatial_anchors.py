from flask import Flask, request
import globals as g
from datetime import datetime
import copy
import argparse
from planner import A_star
from collections import OrderedDict
import gpt2_conversational as gpt2
import mistral_conversational as mistral
import llava_vision as vision
import transit
# import spacy


"""
Simple web application that stores descriptions for anchors associated to their ids
and returns that the description given an id.
"""

app = Flask(__name__)

mappings = dict()
root_anchors = g.load('data/root_anchors.json', default=dict())
distances = g.load('data/distances.json', default=dict())
logs = dict()
log_directory = ''
version = "3.7"
# Load the 'en_core_web_sm' model
# nlp = spacy.load('en_core_web_sm')


@app.route('/add-mapping', methods=['GET', 'POST'])
def add_mapping():
    req = get_request(request)
    print('adding description "{}" to anchor ID "{}"'.format(req.get('description'), req.get('anchor_id')))
    mappings[req.get('anchor_id')] = req.get('description')
    return 'done'


@app.route('/get-description', methods=['GET', 'POST'])
def get_description():
    req = get_request(request)
    print('received: ' + str(req.get('anchor_id')))
    ids = req.get('anchor_id').split('@')
    values = [mappings[k] for k in ids]
    values = 'a {}, and a {}'.format(', '.join(values[:-1]), values[-1]) if len(values) > 1 else 'a ' + values[0]
    print('getting description for anchor ID "{}"'.format(str(ids)))
    return 'There is {} in front of you...'.format(values)


@app.route('/get-reply', methods=['GET', 'POST'])
def get_reply():
    req = get_request(request)  
    print('received: "{}"'.format(req.get('text')))
    return 'I understood: ' + req.get('text')


@app.route('/get-root-anchors', methods=['GET', 'POST'])
def get_root_anchors():
    global root_anchors
    req = get_request(request)
    ver = req.get('version', default='1.0')
    if ver != version:
        d = {'Deprecated version': {'any': {'timestamp': 'update via TestFlight'}}}
        return g.to_json(d)
    return g.to_json(root_anchors)


@app.route('/get-nlu-examples', methods=['GET', 'POST'])
def get_nlu_examples():
    examples = g.load('data/nlu_examples.json', default=dict())
    return g.to_json(examples)


@app.route('/get-session-names', methods=['GET', 'POST'])
def get_session_names():
    global root_anchors
    req = get_request(request)
    ver = req.get('version', default='1.0')
    session_names = list()
    print('received version:', ver, " current:", version)
    if ver != version:
        session_names.append('Deprecated version [update via TestFlight]')
    else:
        for anchors in root_anchors.values():
            if len(anchors) > 0:
                _anchors = list(anchors.values())
                session_names.append('{} [{}]'.format(_anchors[0]['session'], _anchors[0]['timestamp']))
    return g.to_json(session_names)


@app.route('/get-anchors-session', methods=['GET', 'POST'])
def get_anchors_session():
    global root_anchors
    req = get_request(request)
    session = req.get('session')
    version = req.get('version')
    print('>>> ACCESSING SESSION: {}, VERSION: {}'.format(session, version))
    if session in root_anchors:
        return g.to_json(root_anchors[session])
    return '{}'


@app.route('/get-distances', methods=['GET', 'POST'])
def get_distances():
    global distances, root_anchors
    req = get_request(request)
    session = req.get('session')
    if session not in distances:
        distances[session] = dict()
        for anchor1 in root_anchors[session].keys():
            distances[session][anchor1] = dict()
            for anchor2 in root_anchors[session].keys():
                if anchor1 != anchor2:
                    distances[session][anchor1][anchor2] = 100000
    return g.to_json(distances[session])


@app.route('/remove-sessions', methods=['GET', 'POST'])
def remove_sessions():
    global root_anchors, distances
    req = get_request(request)
    sessions = g.from_json(req.get('sessions'))
    timestamp = datetime.now().strftime("%d-%m-%Y_%H-%M-%S")
    g.save('data/backups/root_anchors_backup_{}.json'.format(timestamp), root_anchors)
    g.save('data/backups/distances_backup_{}.json'.format(timestamp), distances)
    for session in sessions:
        if session in root_anchors:
            del root_anchors[session]
        if session in distances:
            del distances[session]
    g.save('data/root_anchors.json', root_anchors)
    g.save('data/distances.json', distances)
    return 'Done!'


@app.route('/create-update-delete-anchors', methods=['GET', 'POST'])
def create_update_delete_anchors():
    global root_anchors, distances
    req = get_request(request)

    print('entering create-update-delete-anchors...')
    upd_anchors = g.from_json(req.get('anchors'))
    print('anchors:')
    print(upd_anchors)
    upd_distances = g.from_json(req.get('distances'))
    print('distances:')
    print(upd_distances)
    deleted = None if req.get('deleted') == 'none' else req.get('deleted')
    session = req.get('session')

    if len(upd_anchors) > 0:
        # create session if it doesn't exist
        if session not in root_anchors:
            root_anchors[session] = dict()
        # add anchors and sort their attributes
        for idx in range(0, len(upd_anchors)):
            root_anchors[session][upd_anchors[idx]['anchorId']] = OrderedDict(sorted(upd_anchors[idx].items()))
            print('inside loop id:', idx)

    # delete anchor (if applicable)
    if deleted is not None:
        print('deleting anchor:', deleted)
        del root_anchors[session][deleted]
        del distances[session][deleted]
        anchors_to_be_deleted = []
        for key in distances[session].keys():
            for ancId in distances[session][key]:
                if ancId == deleted:
                    #del distances[session][key][ancId]
                    anchors_to_be_deleted.append((key, ancId))
        for (key, ancId) in anchors_to_be_deleted:
            del distances[session][key][ancId]
        if len(root_anchors[session]) == 0:
            del root_anchors[session]
    g.save('data/root_anchors.json', root_anchors)

    # distances
    if session not in distances.keys():
        distances[session] = dict()
    for anchor_Id1 in upd_distances.keys():
        for anchor_Id2 in upd_distances[anchor_Id1].keys():
            if anchor_Id1 not in distances[session].keys():
                distances[session][anchor_Id1] = dict()
            distances[session][anchor_Id1][anchor_Id2] = upd_distances[anchor_Id1][anchor_Id2]
    g.save('data/distances.json', distances)

    return ''


@app.route('/update-anchors', methods=['GET', 'POST'])
def update_anchors():
    global root_anchors, distances
    req = get_request(request)
    session = req.get('sessionId')
    ids = g.from_json(req.get('ids'))
    temp_anchors = g.from_json(req.get('anchors'))
    root_anchors[session] = dict()
    for _id in ids:
        root_anchors[session][_id] = temp_anchors[_id]
    distances[session] = g.from_json(req.get('distances'))
    g.save('data/root_anchors.json', root_anchors)
    g.save('data/distances.json', distances)
    return ""


@app.route('/del-anchor', methods=['GET', 'POST'])
def del_anchor():
    global root_anchors
    req = get_request(request)
    anchor_data = g.from_json(req.get('anchor'))
    session = anchor_data['session']
    for anchor in root_anchors[session].values():
        if anchor['anchorId'] == anchor_data['anchorId']:
            print('deleting anchor', anchor['anchor'])
            del root_anchors[session][anchor['anchorId']]
            break
    if len(root_anchors[session].values()) == 0:
        del root_anchors[session]
    g.save('data/root_anchors.json', root_anchors)
    return ''


@app.route('/get-markers', methods=['GET', 'POST'])
def get_markers():
    """
    get a list of all NavCog markers that will be used as recommendations
    while dropping anchors
    """
    return g.to_json(g.load('data/recommendations.json'))


@app.route('/gen-plan', methods=['GET', 'POST'])
def generate_plan():
    global navigation, root_anchors
    req = get_request(request)
    # TODO: call a path planning algorithm
    session = req.get('session')
    anchors = root_anchors[session]
    navigation = validate_navigation(g.load('data/navigation.json'), anchors, session)
    markers = g.load('data/markers.json')
    merged = [g.merge_dict(a, markers[a['navcogId']]['properties'] if a['navcogId'] != 'Custom' else dict()) for a in anchors]
    merged = add_descriptions(merged)
    merged = {m['anchorId']: m for m in merged}
    for (_, anchor) in merged.items():
        for (k, v) in anchor.items():
            anchor[k] = str(v)
    print("navigation count:", len(navigation))
    path = []
    for n in navigation:
        for m in merged.values():
            if n == m['navcogId']:
                path.append(copy.deepcopy(m))
                break
    print('path count: ', len(path))
    path_ids = [a['anchorId'] for a in path]
    idx = 0

    for k, anchor in merged.items():
        if anchor['anchorId'] in path_ids:
            anchor['type'] = 'waypoint'
            idx += 1

    for i in range(len(path)):
        anchor = path[i]
        for (k, v) in anchor.items():
            anchor[k] = str(v)

    merged = add_alias(merged)
    anc_ids = [a['anchorId'] for a in anchors]
    result = {'navcog_ids': navigation, 'anchor_ids': anc_ids, 'path': path, 'anchors': merged}
    g.save('data/results.json', result)
    return g.to_json(result)


@app.route('/add-log', methods=['GET', 'POST'])
def add_log():
    global logs, log_directory
    req = get_request(request)
    # print('entry:', req.get('entry'))
    # print('conversation:', req.get('conversation'))
    entry = g.from_json(req.get('entry'))
    conversation = req.get('conversation')
    if conversation != log_directory:
        log_directory = conversation
        header = conversation.split('__')
        logs = {'session': header[1], 'timestamp': header[0], 'turns': []}
    logs['turns'].append(entry)
    g.save('data/logs/{}.json'.format(conversation), logs, sort_keys=True, indent=4)
    return ''


@app.route('/gen-plan-exp', methods=['GET', 'POST'])
def generate_plan_exp():
    return g.load('data/exp_navigation.json')


@app.route('/gen-plan-prop', methods=['GET', 'POST'])
def generate_plan_prop():
    global root_anchors
    # we need to reload anchors after they have been dropped and before planning
    get_root_anchors()

    req = get_request(request)
    session = req.get('session')
    anchors = root_anchors[session]
    anchor_names = {a['anchor']: a for a in anchors.values()}

    print('start: {}. stop: {}\n'.format(req.get('start'), req.get('stop')))

    floor_connectors = get_paths(anchors)
    result = {'path': dict(), 'anchors': anchors}
    paths_generated = []
    print('get_paths. elevators: ', floor_connectors['elevators'])
    print('get_paths. stairs: ', floor_connectors['stairs'], '\n')
    for key, fc in floor_connectors.items():
        if len(fc) == 0 and key != 'plain route':
            result['path'][key] = []
            print("\nresult['path'][{}]:".format(key), result['path'][key])
            continue

        # A path through the stairs penalizes the elevator waypoints
        # and vice versa.
        penalized = floor_connectors['stairs'] if key == 'elevators' \
            else floor_connectors['elevators'] if key == 'stairs' \
            else floor_connectors['elevators'] + floor_connectors['stairs']
        print('penalizing {}\n'.format(key))
        adjac_list = gen_adjacent_list(anchors, anchor_names, penalized)
        graph = A_star(adjac_list)
        path = graph.a_star_algorithm(req.get('start'), req.get('stop'))
        print('\npath: {}\n'.format(path))
        if path is None or path in paths_generated:
            result['path'][key] = []
            print('No path for {}'.format(key))
            continue
        paths_generated.append(path)
        result['path'][key] = [result['anchors'][k] for k in path]
        print("\nresult['path']['key'] ({}):".format(key), [a['anchor'] for a in result['path'][key]])

    print('\npath:', result)
    print('\n' + '='*50)
    if len(result['path']) == 0:
        return ''
    return g.to_json(result)


def gen_adjacent_list(anchors, anchor_names, penalized):
    adjac_list = dict()
    for key1 in anchors.keys():
        for (link, weight) in anchors[key1]['links'].items():
            key2 = anchor_names[link]['anchorId']
            rev_weight = weight if key2 not in penalized else 100000
            print('key2:', key2, '. in fc?:', key2 in penalized, '. rev_weight:', rev_weight)
            adjac_list = set_weight(adjac_list, key1, key2, rev_weight)
            adjac_list = set_weight(adjac_list, key2, key1, rev_weight)
    print('\nadjac_list:', adjac_list)
    return adjac_list


def set_weight(adjac_list, key1, key2, weight):
    if key1 not in adjac_list.keys():
        adjac_list[key1] = dict()
    adjac_list[key1][key2] = max(adjac_list[key1].get(key2, 0), weight)
    return adjac_list


def get_paths(anchors):
    # let's check if there are multiple paths, that is,
    # if there are elevators and stairs at the same time.
    elevators = []
    stairs = []
    for anchor in anchors.values():
        if anchor['category'] == 'elevator':
            elevators.append(anchor['anchorId'])
        elif anchor['category'] == 'stair':
            stairs.append(anchor['anchorId'])
    # a plain route is a path with no elevators or stairs
    return {'elevators': elevators, 'stairs': stairs, 'plain route': []}


def add_alias(anchors):
    nav, inf = 1, 1
    for key, anchor in anchors.items():
        if anchor['navcogId'] == 'Custom':
            anchor['alias'] = 'INF_{}'.format(inf)
            inf += 1
        else:
            anchor['alias'] = 'NAV_{}'.format(nav)
            nav += 1
    return anchors


def add_descriptions(anchors):
    new_anchors = list()
    for anchor in anchors:
        description = anchor.get('description', '')
        if '_nav_corner' in anchor.get('hulop_sub_category', ''):
            description += "hallway intersection."
        if anchor.get('toilet', 99) != 99:
            description += "toilet for {}. ".format('men' if anchor.get('sex') == 1 else 'women')
        if '_nav_elevator' in anchor.get('hulop_sub_category', ''):
            description += "elevator at the {} floor. Buttons are {}. {}".format(
                anchor['floor'],
                'on the right' if 'button_right' in anchor['hulop_minor_category'] else 'in the middle'
                if 'button_right' in 'button_middle' in anchor['hulop_minor_category'] else 'on the left',
                'It has a braille label.' if 'braille' in anchor['hulop_minor_category'] else '')
        if '_nav_info' in anchor.get('hulop_sub_category', ''):
            description += anchor['name_en'] + '. '
        anchor['description'] = description
        anchor['visited'] = 'false'
        new_anchors.append(cleanup(anchor))
    return new_anchors


@app.route('/process-nlu', methods=['GET', 'POST'])
def process_nlu():
    req = get_request(request)
    print('conversation:', req.get('conversation'))
    result = gpt2.process_nlu(req.get('utterance'))
    # TODO: add entry to log
    # add_log(req.get('conversation'))
    return result


@app.route('/process-nlu-mistral', methods=['GET', 'POST'])
def process_nlu_mistral():
    req = get_request(request)
    print('conversation:', req.get('conversation'))
    result = mistral.process_nlu(req.get('utterance'), req.get('prev_intent'), req.get('prev_entity'))
    # TODO: add entry to log
    # add_log(req.get('conversation'))
    return result


surroundings_dict = dict()
@app.route('/describe-surroundings', methods=['GET', 'POST'])
def describe_surroundings():
    print('request.form:', request.form)
    print('request.args:', request.args)

    uuid = request.args['uuid']
    (message, bytes) = g.upload_file(request.files)
    print(message)
    if message == 'success':
        photos = surroundings_dict.get(uuid, list())
        photos.append(bytes)
        surroundings_dict[uuid] = photos
        if len(photos) >= 3:
            description = vision.get_scene_description(photos, question="", mode='scan-surroundings')
            surroundings_dict[uuid].clear()
            return description
        else:
            return ''
    else:
        return 'REPEAT_PHOTO'


@app.route('/describe-scene', methods=['GET', 'POST'])
def describe_scene():
    (message, bytes) = g.upload_file(request.files)
    print(message)
    print('request.form:', request.form)
    print('request.args:', request.args)
    if message == 'success':
        return vision.get_scene_description([bytes], request.args['question'])
    else:
        return 'REPEAT_PHOTO'


@app.route('/describe-anchor', methods=['GET', 'POST'])
def describe_anchor():
    req = get_request(request)
    return mistral.describe_anchor(req.get('anchor'), req.get('question'), req.get('first_time'))


@app.route('/fetch-buses', methods=['GET', 'POST'])
def fetch_buses():
    return g.to_json(transit.fetch_buses_real_time())


@app.route('/do-postag', methods=['GET', 'POST'])
def do_pos_tag():
    req = get_request(request)
    utterance = req.get('utterance')
    # doc = nlp(utterance)
    # Iterate through the token and print the token text and POS tag
    result = list()
    # for token in doc:
    #     result.append([token.text, token.pos_])
    # result.reverse()
    # print(result)
    return g.to_json(result)


def cleanup(anchor):
    keys = ['anchorId', 'navcogId', 'session', 'description', 'floor', 'hulop_building', 'lat', 'lon', 'timestamp',
            'visited', 'hulop_major_category', 'hulop_sub_category', 'hulop_minor_category', 'batch']
    return {k: v for k, v in anchor.items() if k in keys}


def get_request(req):
    if req.method == 'GET':
        return req.args
    else:
        return req.form


def create_new_anchor(req):
    timestamp = datetime.now().strftime("%d/%m/%Y %H:%M:%S")
    return {
        'anchorId': req.get('anchorId'),
        'navcogId': req.get('navcogId'),
        'session': req.get('session'),
        'batch': req.get('batch'),
        'timestamp': timestamp
    }


def create_new_anchor_prop(req):
    timestamp = datetime.now().strftime("%d/%m/%Y %H:%M:%S")
    return {
        'anchorId': req.get('anchorId'),
        'session': req.get('session'),
        'anchor': req.get('anchor'),
        'type': req.get('type', ''),
        'properties': g.from_json(req.get('properties')),
        'links': g.from_json(req.get('links')),
        'batch': req.get('batch'),
        'isRef': req.get('isRef'),
        'timestamp': timestamp
    }


def validate_navigation(navigation, anchors, session):
    if session in navigation:
        return navigation[session]
    else:
        return [anchor['navcogId'] for anchor in anchors]

# Initialize parser
parser = argparse.ArgumentParser()
 
# Adding optional argument
parser.add_argument("-p", "--Port", help = "Port number")
 
# Read arguments from command line
args = parser.parse_args()


if __name__ == "__main__":
    if args.Port:
        app.run(host="0.0.0.0", port=int(args.Port))
    else:
        app.run(host="0.0.0.0", port=5001)

