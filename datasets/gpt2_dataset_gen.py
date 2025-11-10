import copy
import csv
import random
import json

NUM_DIALOGUES = 1000
dialogues = list()
random.seed(42)

#============ list of intents, slots per intent, and possible values per slot =====

intents_slots = {
    'request-route': ['$destination$'],
    'request-replan': ['$destination$'],
    'confirm-route': ['$route$'],
    'find-object': ['$object$'],
    'is-room-occupied': ['$room$'],
    'recall-object': ['$object$'],
    'dist-to-object': ['$object$'],
    'look-around': [],
    'offer-routes': ['$route-list$'],
    'navigate': ['$action$'],
    'object-found': ['$object$'],
    'object-not-found': ['$object$'],
    'room-empty': ['$room$'],
    'room-occupied': ['$room$', '$persons$'],
    'provide-pos-obj': ['$object$', '$position$', '$distance$'],
    'provide-distance': ['$object$', '$distance$'],
    'list-objects': ['$object-list$']
}


slot_values = {
    '$object$': ['door', 'fridge', 'refrigerator', 'bottle of water', 'microwave oven', 'coffee machine'],
    '$object-list$': ['2 chairs and a table', 'a door, a window, and a table',
                      'a fridge, a microwave oven, and a coffee machine'],
    '$route$': ['route 1', 'route 2'],
    '$position$': ['in front of you', 'behind you', 'on your left', 'on your right', 'slightly to your right', 'slightly to yout left'],
    '$action$': ['turn right and walk 5 steps forward', 'walk 10 steps forward', 'turn left and walk 2 steps forward'],
    '$route-list$': ['route 1: walk 2 steps and... route 2: turn to your left and ... route 3: turn to your right and...'],
    '$distance$': ['{}'.format(d) for d in range(1, 10)],
    '$destination$': ['kitchen', 'conference room'],
    '$room$': ['kitchen', 'conference room'],
    '$persons$': ['{}'.format(d) for d in range(1, 10)]
}

workflows = [
    [
        'request-route',
        'offer-routes',
        'confirm-route',
        'navigate',
        'is-room-occupied',
        'room-empty',
        'look-around',
        'list-objects',
        'find-object',
        'object-found',
        'dist-to-object',
        'provide-distance',
        'recall-object',
        'provide-pos-obj'
    ],
    [
        'request-route',
        'offer-routes',
        'confirm-route',
        'navigate',
        'is-room-occupied',
        'room-empty',
        'look-around',
        'list-objects',
        'find-object',
        'object-not-found',
        'dist-to-object',
        'provide-distance',
        'recall-object',
        'provide-pos-obj'
    ],
    [
        'request-route',
        'offer-routes',
        'confirm-route',
        'navigate',
        'is-room-occupied',
        'room-occupied',
        'request-replan',
        'navigate',
        'look-around',
        'list-objects',
        'find-object',
        'object-found',
        'dist-to-object',
        'provide-distance',
        'recall-object',
        'provide-pos-obj'
    ],
    [
        'request-route',
        'offer-routes',
        'confirm-route',
        'navigate',
        'is-room-occupied',
        'room-occupied',
        'request-replan',
        'navigate',
        'look-around',
        'list-objects',
        'find-object',
        'object-not-found',
        'dist-to-object',
        'provide-distance',
        'recall-object',
        'provide-pos-obj'
    ]
]

#============ load natural language examples (using placeholders)
#============ for both user and system utterances

examples = dict()
with open('examples.csv', 'r') as csvfile:
    csvreader = csv.reader(csvfile)
    fields = next(csvreader)
    for row in csvreader:
        examples[row[0]] = []
        for idx in range(1, len(row)):
            examples[row[0]].append(row[idx])


#============ generation of the dataset of conversations =========#

for i in range(0, NUM_DIALOGUES):
    conversation = {'conversation-id': 'conversation-{}'.format(i), 'turns': []}
    idx = i % 4
    context = dict()
    last_intent = ''
    last_slot = ''
    for j in range(0, len(workflows[idx])):
        speaker = 'user' if j % 2 == 0 else 'system'
        turn = {'speaker': speaker,
                'utterance': '',
                'utt-delex': '',
                'intent': '',
                'slots': dict(),
                'state': dict()} if speaker == 'user' \
            else {'speaker': speaker,
                  'api-call': dict(),
                  'results': dict(),
                  'intent': '',
                  'utt-delex': '',
                  'utterance': ''}
        turn['intent'] = workflows[idx][j]
        turn['utt-delex'] = random.choice(examples[turn['intent']])
        turn['utterance'] = copy.copy(turn['utt-delex'])
        for slot in intents_slots[workflows[idx][j]]:
            value = context[slot] if (slot in context and speaker == 'system') else random.choice(slot_values[slot])
            if speaker == 'user':
                turn['slots'][slot] = value
                context[slot] = value
            else:
                turn['api-call'] = {'api': last_intent, 'parameter': last_slot, 'value': context.get(last_slot, '')}
                turn['results'][slot] = value
            turn['utterance'] = turn['utterance'].replace(slot, value)
        conversation['turns'].append(turn)
        if speaker == 'user':
            turn['state'] = copy.deepcopy(context)
            last_intent = turn['intent']
            last_slot = list(turn['slots'].keys())[0] if len(turn['slots'].keys()) > 0 else ''
        else:
            if turn['intent'] in ['object-found', 'object-not-found', 'room-empty', 'room-occupied']:
                turn['results'][turn['intent']] = 'true'
    dialogues.append(conversation)

# ============ store the conversations in a json =========#
with open('dataset_ubicomp.json', 'w') as outfile:
    json.dump(dialogues, outfile, indent=4)

# ============ generate the dataset  =========#
lines = []
for d in dialogues:
    prior_state = dict()
    for u, s in zip(d['turns'][0::2], d['turns'][1::2]):
        lines.append('<bos>{}'.format(u['utterance']) +
                     '<uud>{}'.format(u['utt-delex']) +
                     '<uin>{}'.format(u['intent']) +
                     '<usl>{}'.format(json.dumps(u['slots'])) +
                     '<pus>{}'.format(json.dumps(prior_state)) +
                     '<ust>{}'.format(json.dumps(u['state'])) +
                     '<api>{}'.format(json.dumps(s['api-call'])) +
                     '<res>{}'.format(json.dumps(s['results'])) +
                     '<sin>{}'.format(s['intent']) +
                     '<sud>{}'.format(s['utt-delex']) +
                     '<sut>{}'.format(s['utterance']) +
                     '<eos>\n')
        prior_state = u['state']
random.shuffle(lines)
with open('dataset_ubicomp.txt', 'w') as outfile:
    outfile.writelines(lines)

print()