import random

import utils as ut


data = ut.load('nlu_examples_llama.json', folder='data/')['data']
examples = []
filename = 'results_llama_t4_mistral_2.json'

results = ut.load(filename, folder='/Users/oscarr/Desktop/results/')
print(data)
score_intent = 0
score_entity = 0
pos = 0
for (intent, examples) in data.items():
    for ex in examples:
        results[pos]['gold_intent'] = intent
        if results[pos]['user_intent'] == intent:
            score_intent += 1
            results[pos]['score_intent'] = 1
        else:
            results[pos]['score_intent'] = 0
        pos += 1
    # if d['z_intent'] == '1':
    #     score_intent += 1
    # if d['z_entity'] == '1':
    #     score_entity += 1
results.append({'score_intent': str(score_intent / pos), 'score_entity': str(score_entity / pos)})
ut.save(filename, results, folder='/Users/oscarr/Desktop/results/')


def pick_entity(ex):
    value = dict()
    value['<object>'] = ['tv', 'microwave', 'sofa', 'bed', 'laptop', 'desk', 'person', 'door', 'window',
                         'coffee machine', 'black and white table']
    value['<place>'] = ['kitchen', 'restroom', 'nsh 6284', 'office 0842', 'ghc building', 'bedroom', 'food court',
                        '2nd floor cafeteria']
    value['<sentence>'] = ['mineral water', 'no pets allowed', 'slippery floor', 'uncle sam wants you']

    for k in value.keys():
        if k in ex:
            entity = random.choice(value[k])
            return entity, ex.replace(k, entity)
    return '', ex


for (k, vals) in data.items():
    for v in vals:
        ex = dict()
        entity, v = pick_entity(v)
        ex['utterance'] = v
        ex['intent'] = k
        ex['entity'] = entity
        examples.append(ex)
ut.save('template3.json', examples, folder='data/')
