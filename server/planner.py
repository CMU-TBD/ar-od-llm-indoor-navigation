from collections import deque

# https://www.pythonpool.com/a-star-algorithm-python/

class A_star:
    def __init__(self, adjac_lis):
        self.adjac_lis = adjac_lis

    def get_neighbors(self, v):
        return self.adjac_lis[v]

    # This is heuristic function which is having equal values for all nodes
    def h(self, n):
        # H = {
        #     'A': 1,
        #     'B': 1,
        #     'C': 1,
        #     'D': 1
        # }
        # return H[n]
        return 1

    def a_star_algorithm(self, start, stop):
        # open_lst is a list of nodes which have been visited, but who's
        # neighbours haven't all been always inspected,
        # It starts off with the start node.
        # And closed_lst is a list of nodes which have been visited
        # and who's neighbors have been always inspected
        open_lst = set([start])
        closed_lst = set([])

        # poo has present distances from start to all other nodes
        # the default value is +infinity
        poo = {}
        poo[start] = 0

        # par contains an adjac mapping of all nodes
        par = {}
        par[start] = start

        while len(open_lst) > 0:
            n = None

            # it will find a node with the lowest value of f() -
            for v in open_lst:
                if n == None or poo[v] + self.h(v) < poo[n] + self.h(n):
                    n = v

            if n == None:
                print('Path does not exist!')
                return None

            # if the current node is the stop
            # then we start again from start
            if n == stop:
                reconst_path = []

                while par[n] != n:
                    reconst_path.append(n)
                    n = par[n]

                reconst_path.append(start)
                reconst_path.reverse()

                print('\nPath found: {}'.format(reconst_path))
                return reconst_path

            # for all the neighbors of the current node do
            for (m, weight) in self.get_neighbors(n).items():
                # if the current node is not presentin both open_lst and closed_lst
                # add it to open_lst and note n as it's par
                if m not in open_lst and m not in closed_lst:
                    open_lst.add(m)
                    par[m] = n
                    poo[m] = poo[n] + weight

                # otherwise, check if it's quicker to first visit n, then m
                # and if it is, update par data and poo data
                # and if the node was in the closed_lst, move it to open_lst
                else:
                    if poo[m] > poo[n] + weight:
                        poo[m] = poo[n] + weight
                        par[m] = n

                        if m in closed_lst:
                            closed_lst.remove(m)
                            open_lst.add(m)

            # remove n from the open_lst, and add it to closed_lst
            # because all of his neighbors were inspected
            open_lst.remove(n)
            closed_lst.add(n)

        print('Path does not exist!')
        return None


# adjac_lis = {
#     'A': [('B', 1), ('C', 3), ('D', 27)],
#     'B': [('D', 15), ('A', 1)],
#     'C': [('D', 12), ('A', 3)],
#     'D': [('A', 27), ('B', 5), ('C', 12)]
# }
# graph1 = A_star(adjac_lis)
# graph1.a_star_algorithm('A', 'D')



# adjac_lis = {
#     'A': [('B', 1), ('F', 1)],
#     'B': [('A', 1), ('C', 1)],
#     'C': [('B', 1), ('D', 1)],
#     'D': [('C', 1), ('E', 1)],
#     'E': [('D', 1), ('K', 1)],
#     'F': [('A', 1), ('G', 1)],
#     'G': [('F', 1), ('H', 1)],
#     'H': [('G', 1), ('I', 1)],
#     'I': [('H', 1), ('K', 1)],
#     'K': [('I', 1), ('E', 1)]
# }
# graph1 = A_star(adjac_lis)
# graph1.a_star_algorithm('A', 'K')



# elevators:
# adjac_lis = {'6bba6b41-3c1c-4a17-9902-2aa221fc8ae2': [('14db13e4-8c30-4085-903a-1b3e871c5d37', 3.4493706226348877),
#                                                       ('499830c5-6edd-423d-b07c-13c323413bdb', 100000)],
#              '14db13e4-8c30-4085-903a-1b3e871c5d37': [('6bba6b41-3c1c-4a17-9902-2aa221fc8ae2', 3.4493706226348877),
#                                                       ('a252f4e3-4b10-4bc1-8507-b1e872697c4c', 2.8015284538269043)],
#              '499830c5-6edd-423d-b07c-13c323413bdb': [('6bba6b41-3c1c-4a17-9902-2aa221fc8ae2', 2.246511220932007),
#                                                       ('b639e0a9-45be-47bf-9ffe-8d01a5d5f271', 100000)],
#              'b639e0a9-45be-47bf-9ffe-8d01a5d5f271': [('499830c5-6edd-423d-b07c-13c323413bdb', 100000),
#                                                       ('cbe79d50-a318-4e4c-8d2e-497969bac7ef', 3.309471607208252)],
#              'cbe79d50-a318-4e4c-8d2e-497969bac7ef': [('a252f4e3-4b10-4bc1-8507-b1e872697c4c', 2.429861068725586),
#                                                       ('b639e0a9-45be-47bf-9ffe-8d01a5d5f271', 100000)],
#              'a252f4e3-4b10-4bc1-8507-b1e872697c4c': [('cbe79d50-a318-4e4c-8d2e-497969bac7ef', 2.429861068725586),
#                                                       ('14db13e4-8c30-4085-903a-1b3e871c5d37', 2.8015284538269043)]}
#
# graph1 = A_star(adjac_lis)
# graph1.a_star_algorithm('6bba6b41-3c1c-4a17-9902-2aa221fc8ae2', 'cbe79d50-a318-4e4c-8d2e-497969bac7ef')
#
# # stairs:
# adjac_lis = {'6bba6b41-3c1c-4a17-9902-2aa221fc8ae2': [('14db13e4-8c30-4085-903a-1b3e871c5d37', 100000),
#                                                       ('499830c5-6edd-423d-b07c-13c323413bdb', 2.246511220932007)],
#              '14db13e4-8c30-4085-903a-1b3e871c5d37': [('6bba6b41-3c1c-4a17-9902-2aa221fc8ae2', 3.4493706226348877),
#                                                       ('a252f4e3-4b10-4bc1-8507-b1e872697c4c', 2.8015284538269043)],
#              '499830c5-6edd-423d-b07c-13c323413bdb': [('6bba6b41-3c1c-4a17-9902-2aa221fc8ae2', 2.246511220932007),
#                                                       ('b639e0a9-45be-47bf-9ffe-8d01a5d5f271', 2.006570339202881)],
#              'b639e0a9-45be-47bf-9ffe-8d01a5d5f271': [('499830c5-6edd-423d-b07c-13c323413bdb', 2.006570339202881),
#                                                       ('cbe79d50-a318-4e4c-8d2e-497969bac7ef', 3.309471607208252)],
#              'cbe79d50-a318-4e4c-8d2e-497969bac7ef': [('b639e0a9-45be-47bf-9ffe-8d01a5d5f271', 3.309471607208252),
#                                                       ('a252f4e3-4b10-4bc1-8507-b1e872697c4c', 2.429861068725586)],
#              'a252f4e3-4b10-4bc1-8507-b1e872697c4c': [('cbe79d50-a318-4e4c-8d2e-497969bac7ef', 2.429861068725586),
#                                                       ('14db13e4-8c30-4085-903a-1b3e871c5d37', 100000)]}
#
# graph1 = A_star(adjac_lis)
# graph1.a_star_algorithm('6bba6b41-3c1c-4a17-9902-2aa221fc8ae2', 'cbe79d50-a318-4e4c-8d2e-497969bac7ef')
