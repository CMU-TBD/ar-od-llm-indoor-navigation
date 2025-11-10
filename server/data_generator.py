# import globals as g
import utils as g
import random

random.seed(42)
examples = g.load('data/nlu_examples_training.json')['data']
entities = g.load('data/examples_entities.json')

all_data = list()
new_examples = dict()
new_entities = dict()
placeholders = ['<destination>', '<object>', '<room>', '<text>', '<anchors>']


def reformat(data, new_data):
    max = 0
    for (key, values) in data.items():
        new_data[key] = []
        for val in values:
            if val not in new_data[key]:
                new_data[key].append(val.lower().replace('.', '').replace('?', '').replace(',', ''))
        if len(new_data[key]) > max:
            max = len(new_data[key])
    return max


def build(example, intent, entity):
    return '<bos>{}<intent>{}<entity>{}<eos>\n'.format(example, intent, entity)

print('reformatting data...')
max_exa = reformat(examples, new_examples)
max_ent = reformat(entities, new_entities)

print('Constructing examples...')
for (intent, exs) in new_examples.items():
    temp_examples = []
    for ex in exs:
        placeholder = set(ex.split()).intersection(set(placeholders))
        if len(placeholder) > 0:
            placeholder = list(placeholder)[0]
            ents = new_entities[placeholder.replace('<', '').replace('>', '')]
            for ent in ents:
                temp_examples.append(build(ex.replace(placeholder, ent), intent, ent))
        else:
            temp_examples.append(build(ex, intent, ' '))
    missing = (max_exa * max_ent) - len(temp_examples)
    while missing > 0:
        temp_examples += random.sample(temp_examples, min(missing, len(temp_examples)))
        missing = (max_exa * max_ent) - len(temp_examples)
    all_data += temp_examples

print('shuffling data...')
random.shuffle(all_data)
point = int(len(all_data) * 0.70)
train = all_data[:point]
test = all_data[point:]

print('saving data...')
g.save_txt('all_data_navigation.txt', all_data, folder='data/train/')
g.save_txt('train_navigation.txt', train, folder='data/train/')
g.save_txt('test_navigation.txt', test, folder='data/train/')
print('Done!')