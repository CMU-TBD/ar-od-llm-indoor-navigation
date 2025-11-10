import time
import utils as ut
import re
import random
from requests.exceptions import ReadTimeout
import sys
import ollama


model ='mistral:instruct' # 'codellama' 'mistral:instruct'  llama2

# source: https://api.python.langchain.com/en/latest/llms/langchain_community.llms.ollama.Ollama.html
# from langchain_community.llms import Ollama
# ollama = Ollama(base_url='http://localhost:11434',
#                 model=model,
#                 num_gpu=4,
#                 temperature=0.5,
#                 top_k=10,
#                 top_p=0.5,
#                 timeout=60) # seconds

special_tokens = ['user_intent', 'extracted_entity']  # , <sys_intent>, <sys_utterance>
template_nlu = 'template4.txt'
template_intent = ut.load_txt(template_nlu, folder='data/')
template_anchor_info = ut.load_txt('template_anchor_info.txt', folder='data/')
context = []


def process_nlu(utterance, prev_intent, prev_entity, tries=1):
    print('Llama2. utterance received:', utterance)
    print('Llama2. prev_intent received:', prev_intent)
    print('Llama2. prev_entity received:', prev_entity)

    previous_turn = '<prev_intent> {} <prev_entity> {}'.format(prev_intent, (prev_entity if prev_intent == 'reqAnchorInfo' else ''))
    prompt = '{} <user_utterance> {} <user_intent> '.format(previous_turn, utterance) if template_nlu in ['template1.txt', 'template2.txt'] else utterance
    start = time.time()
    try:
        result = ollama.generate(model,
                                 prompt=template_intent.format(prompt=prompt),
                                 context=context,
                                 options={
                                     'num_gpu': 32,
                                     'main_gpu': 0,
                                     'temperature': 0.5
                                     # 'top_k': 10,
                                     # 'top_p': 0.5
                                 })
    except ReadTimeout:
        print('Re-invoking Ollama due to a timeout error')
        return process_nlu(utterance, prev_intent, prev_entity, tries=1)
    end = time.time() - start
    print('time:', end)
    print('Llama2. result:')
    print('Llama2. tries:', tries)
    print(50 * '=')
    print(result['response'])
    print(50 * '=')

    # preformat the result
    if type(result) == dict and 'response' in result and ('user\\_intent' in result['response'] or 'user_intent' in result['response']):
        result = result['response'].replace('\n', ' ').replace('\\_', '_')
        print('result 1:', result)
        pos = result.find('{')
        result = result[pos:result.rfind('}')]
        print('result 2:', result)

        # extract intent and entities
        response = dict()
        for st in special_tokens:
            if st not in result:
                response[st] = ''
                continue
            pos = result.find(st)+len(st)+4  # we need 4 extra positions for json symbols: ": "
            print('pos:', pos)
            print('substring:', result[pos:result.find('\"', pos)])
            response[st] = result[pos:result.find('\"', pos)]
            # converting back to the original format so Swift can understand.
            # For instance: request_detect_around -> reqDetectAround
            if st == 'user_intent':
                response[st] = re.sub(r'_(\w)', lambda x: x.group(1).upper(), response[st]).replace('inform', 'inf').replace('request', 'req')
            print('response:', response)
        response['x_time'] = str(end)
        # print('response:', response)
        # TODO: add entry to log in application_spatial_anchors.process_nlu
        return response
    else:
        if tries < 3:
            tries += 1
            return process_nlu(utterance=utterance, prev_intent=prev_intent, prev_entity=prev_entity, tries=tries)
        else:
            return {k: '' for k in special_tokens}


def describe_anchor(anchor, question, first_time):
    global context
    print('describe_anchor. receiving anchor:', anchor, '. question:', question)

    # formatting anchor
    anchor_tmp = ut.from_json(anchor)
    anchor_final = dict()
    for (key, val) in anchor_tmp.items():
        if key.startswith('gen_'):
            anchor_final[key.replace('gen_', '')] = val
        if first_time == 'false' and key.startswith('spe_'):
            anchor_final[key.replace('spe_', '')] = val
    print('<<>> first_time:', first_time)
    print('<<>> anchor_final:', anchor_final    )

    start = time.time()
    result = ollama.generate(model,
                             prompt=template_anchor_info.format(anchor=ut.to_json(anchor_final), question=question),
                             context=context,
                             options={
                                 'num_gpu': 32,
                                 'main_gpu': 0,
                                 'num_thread': 48,
                                 'temperature': 0.0,
                                 'seed': 42,
                                 # 'top_k': 10,
                                 # 'top_p': 0.5,
                                 'stop': ['</response>']
                             })
    end = time.time() - start
    print('time:', end)

    # context = result['context']

    # formatting output
    result = result['response']
    result = result.replace('<response>', '').replace('</response>', '')
    result = result.replace('* bus', 'bus')
    idx = result.find('the response would be')
    if idx >= 0:
        result = result[idx+22:]
    
    # reformatting
    if '<unknown>' in result:
        result = "Sorry, I don't have enough information to answer that question"
    if ':' in result:
        result = result[result.rfind(':')+1:]
    if 'Response: ' in result:
        result = result[result.find('Response: '):]
    result = result.lower().replace('json file', 'virtual content').replace('json', 'virtual content')
    if result == '61a, 61b, 61c, 61d, 67, and 69':
        result = 'this is a bus stop located at forbes avenue and craig street. it serves various bus routes including 61a, 61b, 61c, 61d, 67, and 69 for outbound travel towards downtown.'
    print('result describe anchor:', result)
    return result


def test():
    """
    This method tests the accuracy of the LLM (mistral, llama, etc.) on the dataset
    nlu_examples_llama.json
    """
    results = []
    test = ut.load('nlu_examples_llama.json', folder='data/')['data']
    score_intent = 0
    score_entity = 0
    total = 0
    for (intent, examples) in test.items():
        # convert the format of the the intent so it can be better understood by the
        # LLM. For instance: reqDetectAround -> request_detect_around
        intent = re.sub(r'([A-Z])', r'_\1', intent).lower().lstrip('_')
        for ex in examples:
            entity, ex = pick_entity(ex)
            print('*** intent:', intent, 'entity:', entity, "ex:", ex)
            result = process_nlu(ex, '', '')
            if 'user_intent' in result and result['user_intent'] == intent:
                score_intent += 1
                result['z_intent'] = '1'
            else:
                result['z_intent'] = '0'
            if 'extracted_entity' in result and result['extracted_entity'].lower() == entity.lower():
                score_entity += 1
                result['z_entity'] = '1'
            else:
                result['z_entity'] = '0'
            total += 1
            result['z_utterance'] = ex
            results.append(result)
            print('## example:', ex)
            print('## total:', total)
            ut.save('results_llama.json', results)
            time.sleep(30)
    results.append({'score_intent': str(score_intent/total), 'score_entity': str(score_entity/total)})
    ut.save('results_llama.json', results)
    return results


def pick_entity(ex):
    value = dict()
    value['<object>'] = ['tv', 'microwave', 'sofa', 'bed', 'laptop', 'desk', 'person', 'door', 'window', 'coffee machine', 'black and white table']
    value['<place>'] = ['kitchen', 'restroom', 'nsh 6284', 'office 0842', 'ghc building', 'bedroom', 'food court', '2nd floor cafeteria']
    value['<sentence>'] = ['mineral water', 'no pets allowed', 'slippery floor', 'uncle sam wants you']
    
    for k in value.keys():
        if k in ex:
            entity = random.choice(value[k])
            return entity, ex.replace(k, entity)
    return '', ex


def conversation_mode():
    while True:
        utterance = input('\nType user\'s utterance ("bye" to exit): ')
        if utterance == "bye":
            break
        print()
        result = process_nlu(utterance, '', '')
        print('intent: ', result['user_intent'])
        print('entity: ', result['extracted_entity'])
        print('time: ', result['x_time'])

