import utils as ut
import random

examples = ut.load('nlu_examples.json', folder='data/')
results = {'intents': list()}
grounding = {
    "<destination>": ['kitchen', 'office 123', 'living room', 'restroom', 'restaurant', 'cafeteria'],
    "<object>": ['tv', 'door', 'desk', 'chair', 'table', 'fridge', 'book', 'computer', 'phone'],
    "<room>": ['conference room', "John's office", 'office 567', 'lab', 'printing room', 'bedroom'],
    "<sentence>": ['slippery floor', 'pets not allowed', 'do not enter', 'broken elevator']
}


def ground(example) :
    # '<destination>' if '<destination>' in example else '<object>' if '<object>' in example else '<room>' if '<room>' in example else '<sentence>' if '<sentence>' in grounding.keys() else ''
    result = list(filter(lambda key: key in example, grounding.keys()))
    placeholder = result[0] if result else ''

    if len(placeholder) == 0:
        return example, ''
    entity = random.choice(grounding[placeholder])
    return example.replace(placeholder, entity), entity


# for intent_name, exs in examples['data'].items():
#     intent = {'intent': intent_name, 'description': '', 'examples': list()}
#     for ex in exs:
#         input_text, entity = ground(ex)
#         output_json = {'user_intent': intent_name, 'extracted_entity': entity}
#         intent['examples'].append({'input': input_text, 'output': output_json})
#     results['intents'].append(intent)
# print(results)
# ut.save('examples.json', results, folder='data/')

