package main

levels: []WorldTemplate = {
    // L0
    WorldTemplate {
        entities = {
            Entity {
                color = .none,
                is_active = true,
                start_position = {0.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {10.0, 2.0}
                    }
                }
            },
            Entity {
                color = .orange,
                start_position = {-2.0, 0.0},
                is_active = true,
                data = Player {}
            },
            Entity {
                color = .blue,
                start_position = {4.0, 0.0 + DOOR_Y_OFFSET},
                is_active = true,
                data = Door {}
            },
        }
    },
    // L1
    WorldTemplate {
        entities = {
            Entity {
                color = .none,
                is_active = true,
                start_position = {0.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {8.0, 2.0}
                    }
                }
            },
            Entity {
                color = .none,
                is_active = true,
                start_position = {12.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {8.0, 2.0}
                    }
                }
            },
            Entity {
                color = .orange,
                start_position = {-2.0, 0.0},
                is_active = true,
                data = Player {}
            },
            Entity {
                color = .blue,
                start_position = {14.0, 0.0 + DOOR_Y_OFFSET},
                is_active = true,
                data = Door {}
            }
        }
    },
    // L2
    WorldTemplate {
        entities = {
            Entity {
                color = .none,
                is_active = true,
                start_position = {0.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                    
                }
            },
            Entity {
                color = .none,
                is_active = true,
                start_position = {-8.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                }
            },
            Entity {
                color = .none,
                is_active = true,
                start_position = {8.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                }
            },
            Entity {
                color = .orange,
                start_position = {-10.0, 0.0},
                is_active = true,
                data = Player {}
            },
            Entity {
                color = .blue,
                start_position = {2.0, 0.0 + DOOR_Y_OFFSET},
                is_active = false,
                data = Door {}
            },
            Entity {
                color = .blue,
                start_position = {10.0, 0.0 + TRIGGER_Y_OFFSET},
                is_active = true,
                data = Trigger {
                    allotted_time = 6.0
                }
            },
        }
    },
    // L3
    WorldTemplate {
        entities = {
            Entity {
                color = .none,
                is_active = true,
                start_position = {-16.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                }
            },
            Entity {
                color = .none,
                is_active = true,
                start_position = {-8.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                }
            },
            Entity {
                color = .blue,
                is_active = false,
                start_position = {0.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                }
            },
            Entity {
                color = .none,
                is_active = true,
                start_position = {8.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                }
            },
            Entity {
                color = .orange,
                start_position = {-10.0, 0.0},
                is_active = true,
                data = Player {}
            },
            Entity {
                color = .purple,
                start_position = {10.0, 0.0 + DOOR_Y_OFFSET},
                is_active = true,
                data = Door {}
            },
            Entity {
                color = .blue,
                start_position = {-18.0, 0.0 + TRIGGER_Y_OFFSET},
                is_active = true,
                data = Trigger {
                    allotted_time = 6.0
                }
            },
        }
    },
    // L4
    WorldTemplate {
        entities = {
            Entity {
                color = .none,
                is_active = true,
                start_position = {-16.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                }
            },
            Entity {
                color = .none,
                is_active = true,
                start_position = {-8.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                }
            },
            Entity {
                color = .blue,
                is_active = true,
                start_position = {0.0, 6.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 16.0}
                    }
                }
            },
            Entity {
                color = .none,
                is_active = true,
                start_position = {0.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                }
            },
            Entity {
                color = .none,
                is_active = true,
                start_position = {8.0, -2.0},
                data = Shape {
                    data = Rectangle {
                        size = {6.0, 2.0}
                    }
                }
            },
            Entity {
                color = .orange,
                start_position = {-10.0, 0.0},
                is_active = true,
                data = Player {}
            },
            Entity {
                color = .purple,
                start_position = {10.0, 0.0 + DOOR_Y_OFFSET},
                is_active = true,
                data = Door {}
            },
            Entity {
                color = .blue,
                start_position = {-18.0, 0.0 + TRIGGER_Y_OFFSET},
                is_active = true,
                data = Trigger {
                    allotted_time = 6.0
                }
            },
        }
    }
};