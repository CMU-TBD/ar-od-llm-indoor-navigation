import globals as g
import socket

HOST = "127.0.0.1"  # The server's hostname or IP address
PORT = 65432  # The port used by the server


def process_nlu(utterance):
    print('GPT-2. utterance received:', utterance)

    # uargs = {'utterance': utterance}
    # uargs = gpt2_nav.execute_step(gpt2_nav.sargs, uargs)
    # response = {'userIntent': uargs['intent'], 'entity': uargs['entity']}

    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.connect((HOST, PORT))
        s.sendall(bytes(utterance, 'utf-8'))
        data = s.recv(1024)
        responses = str(data, encoding='utf-8').split('@@')
    response = {'userIntent': responses[0], 'entity': responses[1]}

    # TODO: add entry to log in application_spatial_anchors.process_nlu
    return g.to_json(response)



