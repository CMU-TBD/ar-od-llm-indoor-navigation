from __future__ import absolute_import, division, print_function, unicode_literals

import argparse
import json
import logging
import os
import traceback
import globals as g

import numpy as np
import torch
import torch.nn.functional as F
from tqdm import trange
from transformers import GPT2LMHeadModel, GPT2Tokenizer
import onnxruntime
from onnxruntime.transformers.gpt2_helper import Gpt2Helper
from onnxruntime.quantization import quantize_dynamic, QuantType

from transformers import GPT2Tokenizer

ort_session = None
encodings = dict()

MODEL_CLASSES = {'gpt2': (GPT2LMHeadModel, GPT2Tokenizer)}
logging.basicConfig(format='%(asctime)s - %(levelname)s - %(name)s -   %(message)s',
                    datefmt='%m/%d/%Y %H:%M:%S',
                    level=logging.INFO)
logger = logging.getLogger(__name__)
MAX_LENGTH = int(10000)  # Hardcoded max length to avoid infinite loop
# ALL_MODELS = sum((conf for conf in (GPT2Config.get_config_dict("gpt2"),
#                                     OpenAIGPTConfig.get_config_dict("openai-gpt"))), ())

def truncate(file, tokens, scenario, max_length=None, output_filename=''):
    """
    Simplified version of truncate_examples
    """
    tokenizer_class = GPT2Tokenizer
    tokenizer = tokenizer_class.from_pretrained('gpt2')
    tokenizer.add_special_tokens(ATTR_TO_SPECIAL_TOKEN[scenario])
    trunc_lines = []
    if type(file) == str:
        with open(file) as fp:
            lines = fp.readlines()
    else:
        lines = file
    special_tokens = tokenizer.encode(tokens, add_special_tokens=True)
    largest = 0
    for line in lines:
        tokenized, largest = trunc_example(line, tokenizer, special_tokens, max_length, largest)
        trunc_lines.append(tokenizer.decode(tokenized) + '\n')
    print('DONE! Largest number of tokens: ', largest)
    save_txt((output_filename if output_filename else file), trunc_lines)
    return trunc_lines


def top_k_top_p_filtering(logits, top_k=0, top_p=0.0, filter_value=-float('Inf')):
    """ Filter a distribution of logits using top-k and/or nucleus (top-p) filtering
        Args:
            logits: logits distribution shape (batch size x vocabulary size)
            top_k > 0: keep only top k tokens with highest probability (top-k filtering).
            top_p > 0.0: keep the top tokens with cumulative probability >= top_p (nucleus filtering).
                Nucleus filtering is described in Holtzman et al. (http://arxiv.org/abs/1904.09751)
        From: https://gist.github.com/thomwolf/1a5a29f6962089e871b94cbd09daf317
    """
    top_k = min(top_k, logits.size(-1))  # Safety check
    if top_k > 0:
        # Remove all tokens with a probability less than the last token of the top-k
        indices_to_remove = logits < torch.topk(logits, top_k)[0][..., -1, None]
        logits[indices_to_remove] = filter_value

    if top_p > 0.0:
        sorted_logits, sorted_indices = torch.sort(logits, descending=True)
        cumulative_probs = torch.cumsum(F.softmax(sorted_logits, dim=-1), dim=-1)

        # Remove tokens with cumulative probability above the threshold
        sorted_indices_to_remove = cumulative_probs > top_p
        # Shift the indices to the right to keep also the first token above the threshold
        sorted_indices_to_remove[..., 1:] = sorted_indices_to_remove[..., :-1].clone()
        sorted_indices_to_remove[..., 0] = 0

        # scatter sorted tensors to original indexing
        indices_to_remove = sorted_indices_to_remove.scatter(dim=1, index=sorted_indices, src=sorted_indices_to_remove)
        logits[indices_to_remove] = filter_value
    return logits


def predict(args, model, tokenizer, special_tokens, prompt, stop, length, convert_json=False):
    ctx_tokens, _ = g.trunc_example(prompt, tokenizer, special_tokens, (1024 - length))
    print('args:', args)
    out, gen_element, out_text = gen_output(args, model, tokenizer, ctx_tokens, stop, length)
    prediction = str(gen_element if gen_element is not None else '{}' if out is None else out_text).replace(g.EOS, '').strip()
    if convert_json:
        try:
            return json.loads(prediction)
        except:
            return g.correct_json_syntax(prediction)
    else:
        return prediction


def quantize_onnx_model(onnx_model_path, optimized_model_path, quantized_model_path, model):
    Gpt2Helper.optimize_onnx(onnx_model_path, optimized_model_path, False, model.config.num_attention_heads, model.config.hidden_size)
    quantize_dynamic(optimized_model_path,
                     quantized_model_path,
                     weight_type=QuantType.QInt8)
    print("quantized model saved to: ", quantized_model_path)


def get_onnx_session(model, args):
    global ort_session
    model_name_or_path = args['model_name_or_path'] if isinstance(args, dict) else args.model_name_or_path
    onnx_model_path = '{}.onnx'.format(model_name_or_path)
    onnx_model_path = onnx_model_path.replace('/.onnx', '.onnx')
    optimized_model_path = '{}_fp32.onnx'.format(model_name_or_path[:-1])
    quantized_int8_model_path = '{}_int8.onnx'.format(model_name_or_path[:-1])
    if not os.path.exists(quantized_int8_model_path):
        quantize_onnx_model(onnx_model_path, optimized_model_path, quantized_int8_model_path, model)
    ort_session = onnxruntime.InferenceSession(onnx_model_path, providers=['CUDAExecutionProvider'])


def predict_onnx(args, model, tokenizer, prompt, stop=None, num_tokens_to_produce=30):
    global ort_session, encodings

    device = args['device'] if isinstance(args, dict) else args.device
    temperature = args['temperature'] if isinstance(args, dict) else args.temperature
    num_samples = args['num_samples'] if isinstance(args, dict) else args.num_samples
    repetition_penalty = args['repetition_penalty'] if isinstance(args, dict) else args.repetition_penalty
    top_k = args['top_k'] if isinstance(args, dict) else args.top_k
    top_p = args['top_p'] if isinstance(args, dict) else args.top_p

    use_onnxruntime = (ort_session is not None)
    if stop and stop not in encodings:
        encodings[stop] = tokenizer.encode(stop, add_special_tokens=True)
    eos_token_id = tokenizer.eos_token_id # encodings[stop] if stop else tokenizer.eos_token_id
    encodings_dict = tokenizer.batch_encode_plus([prompt], add_special_tokens=True, padding=True)
    input_ids = torch.tensor(encodings_dict['input_ids'], dtype=torch.int64).to(device)

    attention_mask = torch.tensor(encodings_dict['attention_mask'], dtype=torch.float32).to(device)
    position_ids = (attention_mask.long().cumsum(-1) - 1)
    position_ids.masked_fill_(position_ids < 0, 0)

    num_attention_heads = model.config.n_head
    hidden_size = model.config.n_embd
    num_layer = model.config.n_layer
    past = []
    batch_size = input_ids.size(0)
    sequence_length = input_ids.size(1)
    past_shape = [2, batch_size, num_attention_heads, 0, hidden_size // num_attention_heads]

    for i in range(num_layer):
        past.append(torch.empty(past_shape).type(torch.float32).to(device))
    has_eos = torch.zeros(batch_size, dtype=torch.bool).to(device)
    all_token_ids = input_ids.clone()

    # print(model.device)
    for step in trange(num_tokens_to_produce):
        outputs = inference_with_io_binding(ort_session, model.config, input_ids, position_ids, attention_mask, past,
                                            device)
        next_token_logits = outputs[0][:, -1, :] / (temperature if temperature > 0 else 1.)

        for i in range(num_samples):
            for _ in set(all_token_ids[i].tolist()):
                next_token_logits[i, _] /= repetition_penalty
        filtered_logits = top_k_top_p_filtering(next_token_logits, top_k=top_k, top_p=top_p)

        # Greedy approach is used here. You can easily extend it to use beam search and sampling to pick next tokens.
        if temperature == 0:  # greedy sampling:
            next_tokens = torch.argmax(filtered_logits, dim=-1).unsqueeze(-1)
        else:
            next_tokens = torch.multinomial(F.softmax(filtered_logits, dim=-1), num_samples=1)

        early_finish = encodings[stop][0] == next_tokens.cpu().numpy()[0][0]
        if early_finish:
            break
        has_eos = has_eos | (next_tokens == eos_token_id)
        tokens_to_add = next_tokens.masked_fill(has_eos, eos_token_id)
        all_token_ids = torch.cat([all_token_ids, tokens_to_add], dim=-1)


        # Update input_ids, attention_mask, position_ids and past
        input_ids = tokens_to_add.clone().detach().reshape([batch_size, 1]).to(device)
        position_ids = (position_ids[:, -1] + 1).reshape(batch_size, 1)
        attention_mask = torch.cat([attention_mask, torch.ones([batch_size, 1]).type_as(attention_mask)], 1).to(device)
        past = []
        if not use_onnxruntime:
            past = list(outputs[1])  # past in torch output is tuple
        else:
            for i in range(num_layer):
                past_i = torch.from_numpy(outputs[i + 1]) if isinstance(outputs[i + 1], np.ndarray) else outputs[
                    i + 1].clone().detach()
                past.append(past_i.to(device))

        if torch.all(has_eos):
            break
    out = all_token_ids
    gen_element = None
    out_text = ''
    if out is not None:
        out = out[:, sequence_length:]
        out = out.tolist()
        for o in out:
            text = tokenizer.decode(o, clean_up_tokenization_spaces=True)
            out_text += text
            gen_element = text
    prediction = str(gen_element if gen_element is not None else '{}' if out is None else out_text).replace(g.EOS, '').strip()
    return prediction


def inference_with_io_binding(session, config, input_ids, position_ids, attention_mask, past, device):
    output_shapes = Gpt2Helper.get_output_shapes(batch_size=input_ids.size(0),
                                                 past_sequence_length=past[0].size(3),
                                                 sequence_length=input_ids.size(1),
                                                 config=config)
    output_buffers = Gpt2Helper.get_output_buffers(output_shapes, device)
    print('device:', device)
    print('session:', session, 'input_ids:', input_ids, 'position_ids:', position_ids, 'attention_mask:', attention_mask, 'past:', past, 'output_buffers:', output_buffers, 'output_shapes:', output_shapes)
    io_binding = Gpt2Helper.prepare_io_binding(session, input_ids, position_ids, attention_mask, past,
                                               output_buffers, output_shapes)
    session.run_with_iobinding(io_binding)
    outputs = Gpt2Helper.get_outputs_from_io_binding_buffer(session, output_buffers, output_shapes,
                                                            return_numpy=False)
    return outputs


def sample_sequence(model, length, context, num_samples=1, temperature=1, top_k=0, top_p=0.0,
                    repetition_penalty=1.0, device='cpu'):
    try:
        context = torch.tensor(context, dtype=torch.long, device=device)
        context = context.unsqueeze(0).repeat(num_samples, 1)
        generated = context
        past_key_values = None
        with torch.no_grad():
            for _ in trange(length):
                # inputs = {'input_ids': generated}
                inputs = {'input_ids': context, 'past_key_values': past_key_values, 'use_cache': True}
                try:
                    outputs = model(**inputs)  # Note: we could also use 'past' with GPT-2 (cached hidden-states)
                except:
                    traceback.print_exc()
                    input('press enter')
                past_key_values = outputs[1]
                next_token_logits = outputs[0][:, -1, :] / (temperature if temperature > 0 else 1.)

                for i in range(num_samples):
                    for _ in set(generated[i].tolist()):
                        next_token_logits[i, _] /= repetition_penalty
                filtered_logits = top_k_top_p_filtering(next_token_logits, top_k=top_k, top_p=top_p)
                if temperature == 0:  # greedy sampling:
                    next_token = torch.argmax(filtered_logits, dim=-1).unsqueeze(-1)
                else:
                    next_token = torch.multinomial(F.softmax(filtered_logits, dim=-1), num_samples=1)
                generated = torch.cat((generated, next_token), dim=1)
                context = next_token
    except:
        traceback.print_exc()
        input('press enter')
        return None
    return generated


def gen_output(args, model, tokenizer, context_tokens, stop_token, length, verbose=False):
    try:
        if verbose: print('@@@@@ LENGTH:', length)
        out = sample_sequence(
            model=model,
            context=context_tokens,
            num_samples=args['num_samples'],
            length=length,
            temperature=args['temperature'],
            top_k=args['top_k'],
            top_p=args['top_p'],
            repetition_penalty=args['repetition_penalty'],
            device=args['device'],
        )
        if verbose: print('\n*** GENERATED OUTPUT ***')
        gen_element = None
        out_text = ''
        if out is not None:
            out = out[:, len(context_tokens):].tolist()
            for o in out:
                text = tokenizer.decode(o, clean_up_tokenization_spaces=True)
                out_text += text
                if stop_token in text:
                    text = text[: text.find(stop_token)]
                if verbose: print(text)
                gen_element = text
        if verbose: print('\n*** LATENCY ***')
        return out, gen_element, out_text
    except:
        traceback.print_exc()
        input('press enter')
        return None, None, None


def get_model_tokenizer(args, verbose=True, use_onnx=False):
    length = args['length'] if isinstance(args, dict) else args.length
    model_type = args['model_type'] if isinstance(args, dict) else args.model_type
    model_name_or_path = args['model_name_or_path'] if isinstance(args, dict) else args.model_name_or_path
    scenario = args['scenario'] if isinstance(args, dict) else args.scenario
    fp16 = args['fp16'] if isinstance(args, dict) else args.fp16
    device = args['device'] if isinstance(args, dict) else args.device
    use_onnx = args['use_onnx'] if isinstance(args, dict) else use_onnx

    if length < 0:
        length = MAX_LENGTH  # avoid infinite loop
    model_class, tokenizer_class = MODEL_CLASSES[model_type]
    model = model_class.from_pretrained(model_name_or_path)
    tokenizer = tokenizer_class.from_pretrained(model_name_or_path)
    model.to(device)
    if use_onnx:
        tokenizer.padding_side = "left"
        tokenizer.pad_token = tokenizer.eos_token
        get_onnx_session(model, args)

    orig_num_tokens = len(tokenizer.encoder)
    num_added_toks = tokenizer.add_special_tokens(g.ATTR_TO_SPECIAL_TOKEN[scenario])
    if verbose:
        print('We have added', num_added_toks, 'tokens. original:', orig_num_tokens)
    model.resize_token_embeddings(len(tokenizer))
    if fp16:
        model.half()
    model.eval()
    if not isinstance(args, dict):
        if length < 0 and model.config.max_position_embeddings > 0:
            args.length = model.config.max_position_embeddings
        elif 0 < model.config.max_position_embeddings < args.length:
            args.length = model.config.max_position_embeddings  # No generation bigger than model size
        elif args.length < 0:
            args.length = MAX_LENGTH  # avoid infinite loop
    logger.info(args)
    return model, tokenizer


def extract_args(args=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--model_type", default=(args.get('model_type', None) if args else None), type=str,
                        help="Model type selected in the list: " + ", ".join(MODEL_CLASSES.keys()))
    parser.add_argument("--model_name_or_path", default=(args.get('model_name_or_path', None) if args else None),
                        type=str, help="Path to pre-trained model or shortcut name selected in the list: ")
    parser.add_argument("--prompt", type=str, default="")
    parser.add_argument("--padding_text", type=str, default="")
    parser.add_argument("--length", type=int, default=20)
    parser.add_argument("--num_samples", type=int, default=1)
    parser.add_argument("--temperature", type=float, default=0.0,  #0.2
                        help="temperature of 0 implies greedy sampling")
    parser.add_argument("--repetition_penalty", type=float, default=1.0,
                        help="primarily useful for CTRL model; in that case, use 1.2")
    parser.add_argument("--top_k", type=int, default=50)
    parser.add_argument("--top_p", type=float, default=0.95)
    parser.add_argument("--no_cuda", action='store_true',
                        help="Avoid using CUDA when available")
    parser.add_argument('--seed', type=int, default=42,
                        help="random seed for initialization")
    parser.add_argument('--stop_token', type=str, default=None,
                        help="Token at which text generation is stopped")
    parser.add_argument('--window_size', type=int, default=500,
                        help="max size of the input, bigger inputs are truncated")
    parser.add_argument('--test_file', type=str, default='',
                        help="path of the test file")
    parser.add_argument('--test_file_json', type=str, default='dstc8_testing_526.json',
                        help="path of the test file in json format")
    parser.add_argument("--fp16", action="store_true",
                        help="Whether to use 16-bit (mixed) precision (through NVIDIA apex) instead of 32-bit")
    parser.add_argument('--test_folder', type=str, default='test',
                        help="folder where output will be stored")
    parser.add_argument('--mode', type=str, default=None,
                        help="aps (actual prior dialogue state)")
    parser.add_argument('--pred_usr', action="store_true",
                        help="whether to predict next user utterance")
    parser.add_argument('--scenario', type=str, default=(args.get('scenario', '') if args else ""),
                        help="the name of the scenario so the correct special tokens can be loaded")
    parser.add_argument('--schema_file', type=str, default='',
                        help="service schema to use during evaluations (dev/test)")
    parser.add_argument('--exp', type=str, default='',
                        help="type of experiment to be run")
    args = parser.parse_args()
    args.device = torch.device("cuda" if torch.cuda.is_available() and not args.no_cuda else "cpu")
    args.n_gpu = torch.cuda.device_count()
    args.model_type = args.model_type.lower()
    logger.warning("device: %s, n_gpu: %s, 16-bits training: %s", args.device, args.n_gpu, args.fp16)
    return args


def extract_args_basic(args):
    tuples = [('num_samples', 1), ('temperature', 0.2), ('repetition_penalty', 1.0), ('top_k', 50), ('top_p', 0.95),
              ('no_cuda', False), ('seed', 42), ('test_file', ''), ('test_file_json', 'dstc8_testing_526.json'),
              ('fp16', False), ('test_folder', 'test'), ('scenario', ''), ('length', 100), ('model_keys', [])]
    for (key, value) in tuples:
        if key not in args:
            args[key] = value
    args['device'] = torch.device("cuda" if torch.cuda.is_available() and not args['no_cuda'] else "cpu")
    args['n_gpu'] = torch.cuda.device_count()
    args['model_type'] = args['model_type'].lower()
    # logger.warning("device: %s, n_gpu: %s, 16-bits training: %s", args.device, args.n_gpu, args.fp16)
    return args


def check_calls(predicted, schema):
    for p in predicted:
        if p['service'] not in schema and '_' in p['service']:
            for s in [k for k, v in schema.items()]:
                if p['service'][:p['service'].index('_')] in s:
                    p['service'] = s
                    break
        intents = [i['name'] for i in schema[p['service']]['intents']]
        if p['intent'] not in intents and '_' in p['intent']:
            for i in intents:
                if p['intent'][:p['intent'].index('_')] in i:
                    p['intent'] = i
                    break
    return predicted


def check_slot_values_state(frames, prompt, possible_vals):
    prompt = prompt.lower()
    for frame in frames:
        slots = [val for val in
                 (frame['state']['slot_values'].keys() if 'state' in frame and 'slot_values' in frame['state'] else [])]
        to_remove = []
        for slot in slots:
            should_remove = True
            for val in possible_vals[slot]:
                if val in prompt:
                    should_remove = False
                    break
            if should_remove:
                to_remove.append(slot)
        for tr in to_remove:
            frame['state']['slot_values'].pop(tr)


def pre_execute(args, tokenizer):
    scenario = args['scenario'] if isinstance(args, dict) else args.scenario
    special_tokens = [e for e in g.ATTR_TO_SPECIAL_TOKEN[scenario].values() if type(e) == str] + \
                     g.ATTR_TO_SPECIAL_TOKEN[scenario]['additional_special_tokens']
    special_tokens = tokenizer.encode(special_tokens, add_special_tokens=True)
    return special_tokens