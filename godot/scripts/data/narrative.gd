class_name Narrative
extends RefCounted

## Story content for the game. Originally ported from index.html; the current
## wording is authored in the external "Tower Text Studio" tool and applied here.
##
## PATRONS + LORE make the compendium. Each John Dee interlude is a run of intro
## beats followed by player-chosen topics.


const PATRONS := [
	{
		"id": "johndee",
		"name": "John Dee",
		"occupation": "Elizabeth I's astrologer and master spy",
		"tagline": "The astrologer trades in sight — see what is hidden, know what approaches.",
		"img": "res://assets/patrons/john_dee.jpg",
		"unlocked": true,
		"revealed": true,
		"year": 1564,
		"links": [
			"marie"
		],
		"bio": [
			"John Dee was the most accomplished intellectual of Elizabethan England — a mathematician, cartographer, astronomer, and the personal astrologer of Queen Elizabeth I. It was Dee who calculated the most auspicious date for her coronation. His library at Mortlake was the largest private collection in England, until a mob ransacked it.",
			"He spent years trying to communicate with angels through a crystal ball and a medium named Edward Kelley, recording these conversations in an elaborate cipher. His notation system; Enochian, the supposed language of angels, became a cornerstone of Western occultism.",
			"Dee also traveled undercover as an intelligence agent for Elizabeth's court. He signed his correspondence to the queen \"007\". The two zeros representing a spy's watching eyes, the seven a lucky number."
		],
		"lore_unlocked": false,
		"connection_cost": 500,
		"lore": [
			"Legend has it that Dee visited Mary, Queen of Scots during her captivity, perhaps at Chartley or Fotheringhay, and taught her a card layout he presented as a method of divination. The game was supposedly meant to occupy her mind through the long nights before her execution.",
			"More deeply, Dee believed the universe itself was encoded, that behind the apparent randomness of the cards lay a divine mathematical order. He was one of the first to suspect that the Sacred Shuffle is a source of immense power."
		]
	},
	{
		"id": "marie",
		"name": "The Other Queen",
		"true_name": "Mary, Queen of Scots",
		"occupation": "Queen of Scots, England's royal prisoner",
		"tagline": "The prisoner queen trades in intrigue — remove what blocks you, put what you need in its place.",
		"img": "res://assets/patrons/mary_stuart_portrait.png",
		# Playable, but only once John Dee's thread has been uncovered: that
		# purchase is what sets is_patron_revealed("marie"), so she stays a
		# padlocked "???" on the picker until the player has paid for the lore
		# that names her.
		"unlocked": true,
		"revealed": false,
		# `unlocked` makes her PLAYABLE once revealed; it must not make her
		# visible. Without this the compendium, which shows any unlocked patron,
		# listed her on a brand-new save before John Dee's thread named her.
		"hidden_until_revealed": true,
		"year": 1567,
		"links": [
			"johndee"
		],
		"bio": [
			"Mary became Queen of Scotland when she was just six days old, after her father, James V, died in 1542. Because she was an infant, Scotland was ruled by regents while Mary spent much of her childhood in France, where she was raised at the French court and eventually married the Dauphin, François. When he became King of France in 1559, Mary was briefly Queen of both Scotland and France, but François died only a year later, in 1560, leaving her a widow at eighteen.",
			"Mary returned to Scotland in 1561 to rule in person, landing in a country deeply divided by the Protestant Reformation, while she herself remained Catholic. Her reign was turbulent: she married her cousin Henry Stuart, Lord Darnley, in 1565, and the marriage quickly soured amid political plotting and violence, including Darnley's involvement in the murder of Mary's secretary, David Rizzio. Darnley himself was murdered in 1567, and Mary's swift marriage afterward to James Hepburn, Earl of Bothwell, widely suspected in Darnley's death, scandalized the nobility and triggered a rebellion.",
			"Forced to abdicate in favor of her infant son (who became James VI of Scotland, and later James I of England), Mary fled to England in 1568, seeking the protection of her cousin, Queen Elizabeth I. Instead, Elizabeth had her held in a long series of confinements lasting nearly two decades. Mary became a magnet for Catholic plots aiming to depose Elizabeth and place Mary on the English throne; most damningly the Babington Plot of 1586, in which intercepted letters appeared to show Mary endorsing Elizabeth's assassination. Tried and convicted of treason, Mary was executed at Fotheringhay Castle in February 1587.",
			"Her son James VI later united the crowns of Scotland and England as James I, making Mary, in a sense, the ancestress of the joint British monarchy; a final ironic twist to a reign defined by intrigue, religious conflict, and tragedy."
		],
		"patron_unlock_cost": 1000
	},
	{
		# Glimpsed once, as the stranger who cuts into Mary's final call. He
		# does not exist for the player until then: `appears_when_revealed`
		# keeps him off the compendium and the patron picker entirely (not even
		# a "???"), and the glitch beat in MARIE_FINAL reveals him.
		"id": "russian",
		"name": "Unknown Russian Time Patron",
		"img": "res://assets/patrons/unknown_russian.png",
		"unlocked": false,
		"revealed": false,
		"hidden_until_revealed": true,
		"appears_when_revealed": true,
		"in_development": true,
		"coming": "Coming early 2027",
		# Once the player has met Leo Tolstoy, he IS this voice: the stranger's
		# entry and card give way to his (SaveManager.patron_listed).
		"superseded_by": "tolstoy",
		"bio": [
			"During Mary Stuart's final transmission, on the eve of her execution, another voice broke into the line. Her image dissolved into static, and a stranger spoke:",
			"«Алло? Алло? Здесь кто-нибудь есть?»",
			"The words were Russian. Then the line cleared, and Mary was gone back to her candle. Neither she nor Lord Dee could say who the voice belonged to, or from which century it called.",
			"Somewhere in Russia, a Time Patron is waiting to be found."
		]
	},
	{
		# PLACEHOLDER entry: name, occupation, tagline, year, bio and portrait all
		# stand in until the real ones are written and painted.
		#
		# The voice from Mary's final call. He calls the player himself after a
		# descent whose first two floors cost no life (RunState._tolstoy_call_due),
		# which reveals him (`tolstoy_met`): his compendium entry, his card on the
		# picker and his portrait card back. He becomes playable only once his
		# challenge — the secret Russian Solitaire floor — is won (`unlock_flag`).
		"id": "tolstoy",
		"name": "Leo Tolstoy",
		"occupation": "Novelist and Count of Yasnaya Polyana",
		"tagline": "The count trades in patience — his game is a long one, and every card is already on the table.",
		"img": "res://assets/patrons/leo_tolstoy_placeholder.png",
		"unlocked": false,
		"unlock_flag": "tolstoy_unlocked",
		"locked_hint": "Win his challenge in the house beside the tower.",
		"revealed": false,
		"hidden_until_revealed": true,
		"appears_when_revealed": true,
		"year": 1869,
		"bio": [
			"Placeholder entry. Count Lev Nikolayevich Tolstoy (1828-1910), author of War and Peace and Anna Karenina, was a devoted player of patience.",
			"It was his voice that broke into Mary Stuart's last transmission. He has been watching the Tower from the house beside it, waiting for a player worthy of his game: Russian Solitaire."
		]
	},
	{
		"id": "king",
		"name": "The Sun King",
		"unlocked": false,
		"revealed": false,
		"year": 1660
	},
	{
		"id": "lion",
		"name": "The Old Lion",
		"unlocked": false,
		"revealed": false,
		"year": 1190
	},
	{
		"id": "unknown1",
		"name": "The Emperor",
		"unlocked": false,
		"revealed": false,
		"year": 1804
	},
	{
		"id": "unknown2",
		"name": "The Prisoner",
		"unlocked": false,
		"revealed": false,
		"year": 1789
	}
]

const LORE := [
	{
		"id": "cult",
		"name": "The Cult of Patience",
		"img": "res://assets/patrons/cult_of_patience.jpg",
		"unlocked": true,
		"revealed": true,
		"year": 1650,
		"bio": [
			"The Cult of Patience is an organization whose origins date back at least to the 17th century, perhaps further. Its members share one core conviction: the Sacred Shuffle exists, it is attainable, and whoever possesses it possesses time itself.",
			"Unlike the Time Patrons, who guard the secret out of caution and respect, the Cult wants it for domination. They do not seek to understand Solitaire, they seek to exploit it."
		],
		# People the patrons have come to suspect of belonging to the Cult. Each
		# joins the list once the player has heard the suspicion (`heard`, a
		# profile flag); the compendium logs the transmissions where it is
		# discussed under the list.
		"suspects": [
			{
				"id": "elizabeth",
				"name": "Elizabeth I",
				"note": "Queen of England. Mary Stuart believes her cousin would lead the Cult.",
				"heard": "marie_dialogue3_done"
			}
		],
		"strategy_title": "The Digitization Strategy",
		"strategy": [
			"The digitization of Solitaire in the 1990s was seen by the Cult as a historic windfall. For the first time, millions of games could be played simultaneously, by ordinary people, unaware of what they were searching for.",
			"Their current plan is brutally simple: seize a building, an office tower, a building full of office workers, and force its occupants to play Solitaire continuously, around the clock. By the sheer law of large numbers, the Sacred Shuffle will eventually appear on one of the screens."
		]
	}
]

const DEE_DIALOGUE := [
	{
		"speaker": "scene",
		"text": "Click. Click. Click.",
		"next_label": "Click!",
		"img": "res://assets/intro/intro_click_1.png"
	},
	{
		"speaker": "scene",
		"text": "Click! Click! Click!",
		"next_label": "Click! Click!",
		"img": "res://assets/intro/intro_click_2.png"
	},
	{
		"speaker": "scene",
		"text": "You’ve done it again.",
		"img": "res://assets/intro/intro_click_3.png"
	},
	{
		"speaker": "scene",
		"text": "As you rub the armrests of your cheap office chair, you watch the cards bounce, bounce and bounce with profound satisfaction.",
		"img": "res://assets/intro/intro_bounce.png"
	},
	{
		"speaker": "scene",
		"text": "Another Solitaire game completed, and you’ve beaten your personal record at that!",
		"img": "res://assets/intro/intro_bounce.png"
	},
	{
		"speaker": "scene",
		"text": "As the screen suddenly flickers…",
		"img": "res://assets/intro/intro_bounce.png",
		"flicker_img": "res://assets/intro/intro_face_glimpse.jpg"
	},
	{
		"speaker": "scene",
		"text": "You catch a glimpse of a face.",
		"img": "res://assets/intro/intro_face_glimpse.jpg"
	},
	{
		"speaker": "scene",
		"text": "It takes a moment to realize it's yours.",
		"img": "res://assets/intro/intro_eyes_zoom.jpg",
		"no_crop": true
	},
	{
		"speaker": "scene",
		"text": "You feel strangely compelled to keep looking at your screen, but by the corner of your eye, you notice everyone on the office floor is also mindlessly playing Solitaire."
	},
	{
		"speaker": "scene",
		"text": "Eyes so dead, skin so pale, lips so dry.",
		"imgs": [
			"res://assets/intro/intro_mouth_pixel.png",
			"res://assets/intro/intro_eyes_pixel.png",
			"res://assets/intro/intro_office_worker_1.png",
			"res://assets/intro/intro_office_worker_2.png"
		],
		"arranged": true
	},
	{
		"speaker": "scene",
		"text": "And then you see them.\nWho, or what, are they?\nHow long have they been here?",
		"img": "res://assets/intro/intro_cult.jpg"
	},
	{
		"speaker": "scene",
		"text": "You feel like you're waking up from a long nightmare... into something worse.\n\nStartled, you ask yourself…"
	},
	{
		"speaker": "you",
		"choices": [
			"How long have I been playing Solitaire?"
		]
	},
	{
		"speaker": "scene",
		"text": "Before you can even think of an answer, your screen flickers again."
	},
	{
		"speaker": "scene",
		"text": "This time, you’re not looking at your face."
	},
	{
		"speaker": "dee",
		"scene": true,
		"text": "It's a bearded man with a look straight out of a 17th century painting."
	},
	{
		"speaker": "you",
		"choices": [
			"I have definitely been playing too long…",
			"Is this a feature or a bug?"
		]
	},
	{
		"speaker": "dee",
		"scene": true,
		"text": "The face starts talking. It’s talking to you."
	},
	{
		"speaker": "dee",
		"scene": true,
		"text": "You wonder if you’re more confused by the fact that it’s talking to you or by the fact that it somehow knows what you were thinking."
	},
	{
		"speaker": "dee",
		"text": "You have been playing a long time. But that is not important for now."
	},
	{
		"speaker": "you",
		"text": "Who are you?"
	},
	{
		"speaker": "dee",
		"text": "My name is John Dee. Advisor and astrologer of Queen Elizabeth the First. I will die in 1608. From your point of view, I have been dead since 1608."
	},
	{
		"speaker": "you",
		"text": "What the hell?"
	},
	{
		"speaker": "dee",
		"text": "A peculiar phrasing, but hell indeed! Hear me now, and hear me well. I wish I had a calmer way to say this, but I do not: the fate of human civilization hangs in the balance."
	},
	{
		"speaker": "dee",
		"text": "The Cult of Patience has seized the counting-house where you work, through means I won’t dignify to qualify as magic. They have been making you play Solitaire repeatedly, endlessly. Has it been days? Weeks? Months? I am not sure myself."
	},
	{
		"speaker": "you",
		"choices": [
			"Let’s say I believe you. Why Solitaire?"
		]
	},
	{
		"speaker": "dee",
		"text": "There are 52 cards in a standard deck in Solitaire. There are 80,658,175,170,943,878,571,660,636,856,403,\n766,975,289,505,440,883,277,824,000,000,000,000 possible arrangements."
	},
	{
		"speaker": "dee",
		"text": "To better understand the magnitude of this number : It is more than the quantity of atoms that form the Earth."
	},
	{
		"speaker": "you",
		"text": "Whoa."
	},
	{
		"speaker": "dee",
		"text": "There is one particular arrangement. The Sacred Shuffle. It does something extraordinary."
	},
	{
		"speaker": "dee",
		"text": "It gives dominion over time, way beyond the childish dark arts the Cult currently dabbles in, and way beyond the simple time projection I am using to contact you."
	},
	{
		"speaker": "you",
		"text": "But what does all this have to do with me?"
	},
	{
		"speaker": "dee",
		"text": "Only you can stop them."
	},
	{
		"speaker": "you",
		"text": "Huh, OK? How?"
	},
	{
		"speaker": "dee",
		"text": "By playing Solitaire. Repeatedly. Endlessly."
	},
	{
		"speaker": "you",
		"text": "Great."
	},
	{
		"speaker": "dee",
		"text": "We will talk more later. Now, you must play or the Cult will notice you and kill you!"
	},
	{
		"speaker": "dee",
		"text": "Play Solitaire or die!"
	}
]

const VICTORY_LINES := [
	"You have shown why you were chosen by the Sacred Shuffle. I am afraid, though, this journey is only beginning.",
	"Our victory over the Cult of Doom will only be complete when all Time Patrons are revealed."
]

const VICTORY_CHOICES := [
	"Alright, reset time!",
	"I just want to go home."
]

const VICTORY_RESPONSES := [
	"That is the spirit!",
	"Not until our work is done."
]

const DEE_CHECKIN_INTRO := [
	{
		"speaker": "dee",
		"text": "You are doing well. You have a moment’s respite. If you have any questions, I will answer them to the extent of my knowledge."
	}
]

const DEE_CHECKIN_TOPICS := [
	{
		"id": "who",
		"question": "Who are these guys, anyway?",
		"beats": [
			{
				"speaker": "dee",
				"text": "They call themselves the Cult of Patience. I call them the Cult of Doom."
			},
			{
				"speaker": "dee",
				"text": "The earlier traces of their existence date back to the 17th century, but they may have existed even before then."
			},
			{
				"speaker": "dee",
				"text": "They have been trying to play the Sacred Shuffle for centuries. In the shadows."
			},
			{
				"speaker": "you",
				"text": "What’s different now?"
			},
			{
				"speaker": "dee",
				"text": "The Digital Age."
			},
			{
				"speaker": "dee",
				"text": "A single game of cards, dealt and shuffled by hand, takes no small measure of time to set in order and play to its end. With these machines of your time, hundreds, thousands shuffles can be generated and played in mere seconds."
			},
			{
				"speaker": "you",
				"text": "Who’s behind the masks?"
			},
			{
				"speaker": "dee",
				"text": "Nobility rejects, revolution survivors, ex-political prisoners. People who fell from high, in terms of their position in society. Their obsessive need for wealth, power and stature has twisted their minds beyond recognition."
			},
			{
				"speaker": "dee",
				"text": "They have extended their lives with dangerous dark arts. The longer they live, the less human they become. Only the obsession remains."
			},
			{
				"speaker": "dee",
				"text": "Their masks are not meant to hide their identity, they’re meant to hide from themselves their own hideous faces."
			}
		]
	},
	{
		"id": "why",
		"question": "Why do they want the Sacred Shuffle?",
		"beats": [
			{
				"speaker": "dee",
				"text": "Time and change are their enemies. They believe the Sacred Shuffle can take them back to a time where they were at the height of their power, and keep them there, forever."
			},
			{
				"speaker": "you",
				"text": "They want to make everything great again, huh."
			},
			{
				"speaker": "dee",
				"text": "Hardly. Time would be broken. It would no longer pass. They would be princes, kings, emperors, in their own individual timeloops. At least, that’s my theory. It’s better to not find out."
			},
			{
				"speaker": "you",
				"text": "I get the picture; everyone else would be their NPCs."
			},
			{
				"speaker": "dee",
				"text": "NPC?"
			},
			{
				"speaker": "you",
				"text": "Never mind."
			}
		]
	},
	{
		"id": "involved",
		"question": "Why are you involved in all this?",
		"beats": [
			{
				"speaker": "dee",
				"text": "I have been studying the history and variants of the game you call Solitaire since my years spent in Rudolf II’s court in Prague, the center of Kabbalistic scholarship."
			},
			{
				"speaker": "dee",
				"text": "Another name Solitaire goes by is Patience. The Scandinavian word for patience is kabale."
			},
			{
				"speaker": "dee",
				"text": "While it did become a game of patience for the impatient, it’s roots lie in divination. You could say I have a passion for ciphers, secret languages, the mathematical codes that rule the cosmos."
			},
			{
				"speaker": "dee",
				"text": "As I came to understand the power of a deck of cards, I managed to establish connections through time with other souls who became aware of the existence of the Sacred Shuffle, and shared my concern about the Cult of Doom."
			},
			{
				"speaker": "you",
				"text": "Like a group of super good guys."
			},
			{
				"speaker": "dee",
				"text": "Good? Don’t fool yourself into thinking I operate in the name of good, or that any other of the Time Patrons have good intentions. We each have our own incentives."
			},
			{
				"speaker": "you",
				"text": "Like what?"
			},
			{
				"speaker": "dee",
				"text": "Wealth, power and stature."
			},
			{
				"speaker": "you",
				"text": "…"
			},
			{
				"speaker": "dee",
				"text": "The only difference between the Time Patrons and the Cult of Doom is that we accept time and change, and rather achieve wealth, power and stature by the natural order of things."
			},
			{
				"speaker": "you",
				"text": "And by NOT destroying human civilization as we know it."
			},
			{
				"speaker": "dee",
				"text": "You can trust that, but don’t trust anybody."
			}
		]
	},
	{
		"id": "role",
		"question": "What is my role in all this?",
		"beats": [
			{
				"speaker": "dee",
				"text": "You are destined to play the Sacred Shuffle."
			},
			{
				"speaker": "you",
				"text": "Great, so we’ve already won in the future?"
			},
			{
				"speaker": "dee",
				"text": "No. Some things are written. Others remain in ceaseless... shuffle."
			},
			{
				"speaker": "you",
				"text": "Ha."
			},
			{
				"speaker": "dee",
				"text": "You WILL play the Sacred Shuffle. But, who will profit from it? The Cult? You? Humanity?"
			},
			{
				"speaker": "you",
				"text": "You?"
			},
			{
				"speaker": "dee",
				"text": "I’m afraid you have no choice but to trust me."
			},
			{
				"speaker": "you",
				"choices": [
					"...",
					"I guess.",
					"OK, I will trust you for now."
				]
			},
			{
				"speaker": "dee",
				"text": "We hold one great advantage over the Cult. A card up our sleeve, in a manner of speaking!"
			},
			{
				"speaker": "you",
				"text": "Were you the Queen's official punster?"
			},
			{
				"speaker": "dee",
				"text": "The Cult does not know that the Sacred Shuffle does not choose a screen. It chooses a player. They do not know you have been chosen. They cannot know. You have to keep playing and beat a shuffle on every floor."
			},
			{
				"speaker": "you",
				"text": "Ten floors. So ten games and that’s it?"
			},
			{
				"speaker": "dee",
				"text": "Not quite. When you leave the building, time will reset. You will have to do it again. To put it in simple terms: we cannot do it alone. You are performing a summoning ritual."
			},
			{
				"speaker": "you",
				"text": "Who I am summoning?"
			},
			{
				"speaker": "dee",
				"text": "Your other patrons through the ages. People who by fate or by chance got close to the Sacred Shuffle and whose destinies were forever intertwined with the cosmic mathematics of Solitaire."
			},
			{
				"speaker": "dee",
				"text": "Kings, Queens, Emperors, Prisoners, Poets and Adventurers, among others."
			}
		]
	}
]

const DEE_DIALOGUE3_INTRO := [
	{
		"speaker": "dee",
		"text": "You are now more than halfway through. Take a break. Go drink some water."
	},
	{
		"speaker": "you",
		"text": "I don’t think The Cult of Doom brought any water bottles."
	},
	{
		"speaker": "dee",
		"text": "Oh, I wasn’t talking to you."
	},
	{
		"speaker": "you",
		"text": "Huh?"
	},
	{
		"speaker": "dee",
		"text": "Never mind. Do you have any other questions? The other Time Patrons might not be as helpful as I."
	},
	{
		"speaker": "you",
		"text": "You keep mentioning other Time Patrons…"
	}
]

const DEE_DIALOGUE3_TOPICS := [
	{
		"id": "who",
		"question": "Who are they?",
		"beats": [
			{
				"speaker": "dee",
				"text": "Mostly nobles, kings, princesses, lords…"
			},
			{
				"speaker": "you",
				"text": "Great, I’m caught between two groups of rich people fighting for more power."
			},
			{
				"speaker": "dee",
				"text": "I’m afraid that’s how human history goes. I presume it’s still the case in your time."
			},
			{
				"speaker": "you",
				"text": "…pretty much."
			},
			{
				"speaker": "dee",
				"text": "A lot of them also fell from high, found hardship, exile, captivity, and in duress, almost touched the Sacred Shuffle."
			},
			{
				"speaker": "you",
				"text": "What do you mean « almost »?"
			},
			{
				"speaker": "dee",
				"text": "They got close to the Sacred Shuffle by helping you find it."
			},
			{
				"speaker": "you",
				"text": "I’m confused."
			},
			{
				"speaker": "dee",
				"text": "Time paradoxes tend to do that."
			}
		]
	},
	{
		"id": "connection",
		"question": "What is their connection to Solitaire?",
		"beats": [
			{
				"speaker": "dee",
				"text": "You are."
			},
			{
				"speaker": "you",
				"text": "…"
			},
			{
				"speaker": "dee",
				"text": "Through Solitaire, they will talk to you from their time period, as I am doing. Through you, they are connected to the Sacred Shuffle."
			},
			{
				"speaker": "you",
				"text": "Which I haven’t found yet."
			},
			{
				"speaker": "dee",
				"text": "Our crude human senses can only perceive time as linear, but it is not. All of this has happened before…"
			},
			{
				"speaker": "you",
				"text": "…all of this will happen again. How did I know that?"
			},
			{
				"speaker": "dee",
				"text": "Your memory is starting to leak through time. Even if you think this is the first time we’re having this conversation, it could be the millionth time."
			},
			{
				"speaker": "you",
				"text": "That’s encouraging."
			}
		]
	},
	{
		"id": "when",
		"question": "When will I meet them?",
		"beats": [
			{
				"speaker": "dee",
				"text": "You have to contact them."
			},
			{
				"speaker": "you",
				"text": "How?"
			},
			{
				"speaker": "dee",
				"text": "You need to generate Time Energy, but also you need to weave the threads of time, find the connections between the Time Patrons. Even I do not know all their identities. There is one from my time..."
			},
			{
				"speaker": "you",
				"text": "Who?"
			},
			{
				"speaker": "dee",
				"text": "Mary Stuart, Queen of the Scots."
			},
			{
				"speaker": "you",
				"text": "Who?"
			},
			{
				"speaker": "dee",
				"text": "Don’t they teach history in your time? Never mind. Just remember her name."
			}
		]
	}
]

const DEE_FINAL := [
	{
		"speaker": "dee",
		"text": "You’re almost at the end of the loop. You’re about to face your greatest challenge yet."
	},
	{
		"speaker": "you",
		"text": "Any advice?"
	},
	{
		"speaker": "dee",
		"text": "Yes. Patience."
	},
	{
		"speaker": "you",
		"text": "Another pun?"
	},
	{
		"speaker": "dee",
		"text": "No. All you need to win is patience."
	},
	{
		"speaker": "you",
		"text": "What if I win?"
	},
	{
		"speaker": "dee",
		"text": "Go through the challenges of the Cult of Doom again, keep weaving the threads of the secret history of Solitaire and find the Sacred Shuffle!"
	}
]


# ══════════════════════════════════════════════════════════════════════════════
#  Mary Stuart
# ══════════════════════════════════════════════════════════════════════════════
#
# Final, authored text: MARIE_GREETING ("Conversation 1"), MARIE_CHECKIN_*
# ("D1"), MARIE_DIALOGUE3_* (the second pause), MARIE_FINAL (before the last
# floor) and MARIE_VICTORY (the run won). MARIE_DEFEAT is still a PLACEHOLDER,
# written to stand up the structure: its routing is final, the words are not. None of Mary's lines are translated yet, so French, Spanish
# and Portuguese players see the English until they are.
#
# MARIE_FINAL carries the one "glitch" beat: a stranger cuts into the call
# and speaks Russian (shown in Cyrillic, never translated), teasing the next
# Time Patron. The dialogue screen turns her feed to snow for that line.
#
# Mary speaks as "marie" (the patron id), so the dialogue screen gives her the
# speech bubble and her own portrait, exactly as it does Dee.
#
# Where her scenes play, mirroring Dee's:
#   MARIE_GREETING        straight after she is chosen on the patron picker
#   MARIE_CHECKIN_*       after floor 3 (index 2), intro + a menu of topics
#   MARIE_DIALOGUE3_*     after floor 6 (index 5), intro + a menu of topics
#   MARIE_FINAL           after floor 9 (index 8)
#   MARIE_VICTORY         on winning the run (Dee has VICTORY_* for his). A
#                         straight scene: no choice, it ends on the player's
#                         promise. The Sacred Shuffle cannot be reached yet,
#                         so this is the only ending a run with her has.
#   MARIE_DEFEAT          on losing the last life — new, Dee has no equivalent

const MARIE_GREETING := [
	{
		"speaker": "marie",
		"text": "Hello? Are you the savior Lord Dee just announced to me?"
	},
	{
		"speaker": "you",
		"text": "I hope so. Are you Mary Stuart?"
	},
	{
		"speaker": "marie",
		"text": "Maybe manners and protocol don't matter in your time, but you will address me as Your Majesty."
	},
	{
		"speaker": "you",
		"text": "Well, I am not your subject."
	},
	{
		"speaker": "marie",
		"text": "Lord Dee has shown me how to see the future. Do you know why?"
	},
	{
		"speaker": "you",
		"text": "To thwart the Cult of Patience's plans to find the Sacred Shuffle?"
	},
	{
		"speaker": "marie",
		"text": "Yes, but I would only care about such a thing if I knew my end would mean something. You see, I am about to be executed in a few hours."
	},
	{
		"speaker": "you",
		"text": "I am sorry..."
	},
	{
		"speaker": "marie",
		"text": "Your pity is meaningless. Listen: I know now, thanks to Lord Dee, that my son will live to become the first monarch to rule over the kingdoms of England and Scotland."
	},
	{
		"speaker": "marie",
		"text": "And I know that in your time, the current ruler of England is Elizabeth II, a descendant of mine. Are you not in Canada, still a dominion of England?"
	},
	{
		"speaker": "you",
		"choices": [
			"Huh...",
			"Yes.",
			"I guess..."
		]
	},
	{
		"speaker": "marie",
		"text": "So, you are a subject of mine."
	},
	{
		"speaker": "you",
		"text": "..."
	},
	{
		"speaker": "marie",
		"text": "That's settled. Now, as your queen, I command you: beat the Cult of Patience, find the Sacred Shuffle, and make sure the timeline is preserved for my descendants so that I can die in peace. Is that clear?"
	},
	{
		"speaker": "you",
		"choices": [
			"Yes, my queen.",
			"Yes, Your Majesty.",
			"Crystal clear."
		]
	}
]

const MARIE_CHECKIN_INTRO := [
	{
		"speaker": "marie",
		"text": "You are doing well, but we are far from done."
	},
	{
		"speaker": "you",
		"text": "What about you, are you okay?"
	},
	{
		"speaker": "marie",
		"text": "Is that pity, again?"
	},
	{
		"speaker": "you",
		"choices": [
			"Just curiosity.",
			"Just caring, I guess?",
			"Just a subject looking out for his monarch."
		]
	},
	{
		"speaker": "marie",
		"text": "To be frank, this is all very surreal. I wouldn't know where to start."
	}
]

const MARIE_CHECKIN_TOPICS := [
	{
		"id": "dee",
		"question": "How do you know John Dee?",
		"beats": [
			{
				"speaker": "marie",
				"text": "I do not know much about him, except what is public knowledge. Some time ago, he started visiting me in secret. I did not give much credence to his warnings about the Cult of Patience."
			},
			{
				"speaker": "marie",
				"text": "Until today. I now understand he was preparing my mind, as this would have been too much to learn in a single night. He showed me this game of patience... this Solitaire... and how to use it to see the future of my royal lineage."
			}
		]
	},
	{
		"id": "execution",
		"question": "Why will you be executed?",
		"beats": [
			{
				"speaker": "marie",
				"text": "They say I plotted against my cousin, Queen Elizabeth."
			},
			{
				"speaker": "you",
				"text": "Wait, I thought you were the queen."
			},
			{
				"speaker": "marie",
				"text": "*sigh*"
			},
			{
				"speaker": "marie",
				"text": "I became Queen of Scotland a few days after my birth. I later became Queen of France through marriage. And then I returned to Scotland to reclaim my throne."
			},
			{
				"speaker": "marie",
				"text": "Because of religious shenanigans between Catholics and Protestants, they made me abdicate my throne, so I fled to England."
			},
			{
				"speaker": "you",
				"text": "So you tried to take a third throne in England?"
			},
			{
				"speaker": "marie",
				"text": "As a Stuart, I had a stronger claim to the throne of England than my cousin Elizabeth, especially considering she couldn't produce an heir."
			},
			{
				"speaker": "you",
				"text": "So, you did plot against her?"
			},
			{
				"speaker": "marie",
				"text": "What do your history books say?"
			},
			{
				"speaker": "you",
				"text": "I have no idea."
			},
			{
				"speaker": "marie",
				"text": "Then, you will find out when all this is done and you have the luxury of reading a history book."
			},
			{
				"speaker": "marie",
				"text": "After all, who am I to argue with history?"
			}
		]
	},
	{
		"id": "cult",
		"question": "What do you know about the Cult of Patience?",
		"beats": [
			{
				"speaker": "marie",
				"text": "Not much, and I don't care about their history or who they are. All I need to know is that they are jeopardizing the future of my lineage, and I won't stand for it."
			}
		]
	},
	{
		"id": "solitaire",
		"question": "What's your connection to Solitaire?",
		"beats": [
			{
				"speaker": "marie",
				"text": "None. While I love playing cards, I've always played games with my entourage. The first time I laid my eyes upon a Solitaire game was a few hours ago, when Lord Dee came to show it to me."
			}
		]
	}
]

const MARIE_DIALOGUE3_INTRO := [
	{
		"speaker": "marie",
		"text": "Halfway down, and still alive. One of us is doing well."
	},
	{
		"speaker": "you",
		"text": "Are you still... you know. Hours away?"
	},
	{
		"speaker": "marie",
		"text": "Time is strange tonight. The candle has not moved since we spoke. I suspect Lord Dee's doing."
	},
	{
		"speaker": "you",
		"text": "That's good news, right?"
	},
	{
		"speaker": "marie",
		"text": "Do not mistake a delay for a pardon. Now, I have been thinking about this Cult of yours. I have a theory, and you will listen to it."
	},
	{
		"speaker": "you",
		"text": "Go ahead."
	},
	{
		"speaker": "marie",
		"text": "If the Cult already existed in my time, I know exactly who would be at its head. My cousin Elizabeth."
	},
	{
		"speaker": "you",
		"text": "That was fast."
	},
	{
		"speaker": "marie",
		"text": "I have had nineteen years in captivity to think about her. It was hardly a difficult question."
	},
	{
		"speaker": "marie",
		"text": "She has held her throne for twenty-eight years. No husband. No heir. Half of Europe wants her dead, and yet she lives on, untouched."
	},
	{
		"speaker": "marie",
		"text": "A reign like that is either a miracle or a bargain. And I do not believe God is that fond of her."
	},
	{
		"speaker": "you",
		"text": "Apparently the Cult members wear animal masks. They say the dark arts disfigure them."
	},
	{
		"speaker": "marie",
		"text": "Do they now."
	},
	{
		"speaker": "marie",
		"text": "That would explain her face. She paints it as white as a wall, every single day. To hide the scars of the smallpox, they claim."
	},
	{
		"speaker": "marie",
		"text": "Smallpox. How convenient."
	}
]

const MARIE_DIALOGUE3_TOPICS := [
	{
		"id": "occult",
		"question": "Why would Elizabeth turn to the occult?",
		"beats": [
			{
				"speaker": "marie",
				"text": "To keep what she has. That is all she has ever done."
			},
			{
				"speaker": "marie",
				"text": "She chose the very day of her coronation by reading the stars. Ask your history books if you doubt me."
			},
			{
				"speaker": "you",
				"text": "Okay, but picking a lucky date isn't exactly joining a cult."
			},
			{
				"speaker": "marie",
				"text": "It is the first step. First you ask the stars for a good day. Then you ask the cards for a good year. Then you ask them for a crown that never falls."
			},
			{
				"speaker": "marie",
				"text": "Patience is a queen's greatest weapon. Who better to found a Cult of it than a queen who has waited out every one of her enemies?"
			},
			{
				"speaker": "you",
				"text": "Including you."
			},
			{
				"speaker": "marie",
				"text": "...Including me."
			}
		]
	},
	{
		"id": "dee",
		"question": "Isn't John Dee Elizabeth's astrologer?",
		"beats": [
			{
				"speaker": "marie",
				"text": "He is."
			},
			{
				"speaker": "you",
				"text": "So why do you trust him?"
			},
			{
				"speaker": "marie",
				"text": "Who said I trust him?"
			},
			{
				"speaker": "marie",
				"text": "A man who serves the Queen of England and secretly visits her prisoner is either a traitor or bait. I have not yet decided which."
			},
			{
				"speaker": "marie",
				"text": "Either way, he showed me my son on a throne. A liar would have shown me my own."
			}
		]
	},
	{
		"id": "elizabeth",
		"question": "What will you do if Elizabeth is part of it?",
		"beats": [
			{
				"speaker": "marie",
				"text": "In a few hours? Nothing. I will be dead."
			},
			{
				"speaker": "marie",
				"text": "But my son will sit on her throne after her. If she built this Cult to keep her crown, it will pass to a Stuart all the same."
			},
			{
				"speaker": "marie",
				"text": "There is a certain justice in that. Do try not to ruin it."
			}
		]
	}
]

const MARIE_FINAL := [
	{
		"speaker": "marie",
		"text": "The candle is burning again."
	},
	{
		"speaker": "you",
		"text": "What?"
	},
	{
		"speaker": "marie",
		"text": "Since you first spoke to me, it had not moved. Now look at it. Time has remembered me."
	},
	{
		"speaker": "marie",
		"text": "I can hear them in the hall below. The scaffold. They are testing the boards."
	},
	{
		"speaker": "you",
		"text": "Your Majesty..."
	},
	{
		"speaker": "marie",
		"text": "I told myself I was ready. I have had nineteen years to be ready."
	},
	{
		"speaker": "marie",
		"text": "I am not."
	},
	{
		"speaker": "marie",
		"text": "I am afraid. There. A queen should never say such a thing aloud."
	},
	{
		"speaker": "you",
		"text": "Time is more complicated than it looks. We're talking right now, across four hundred years."
	},
	{
		"speaker": "you",
		"text": "And we're stuck in a time loop. For all we know, this is the thousandth time we've had this conversation."
	},
	{
		"speaker": "marie",
		"text": "The thousandth time. And I still have not found my courage."
	},
	{
		"speaker": "you",
		"text": "You may die today, but..."
	},
	{
		"speaker": "you",
		"choices": [
			"You will also live forever.",
			"You will be remembered.",
			"We will speak again."
		]
	},
	{
		"speaker": "marie",
		"text": "..."
	},
	{
		"speaker": "marie",
		"text": "Thank you."
	},
	{
		"speaker": "marie",
		"text": "Enough. You did not descend this far to comfort a dying woman."
	},
	{
		"speaker": "you",
		"text": "Do you know who the next Time Patron will be?"
	},
	{
		"speaker": "marie",
		"text": "I have no idea. Lord Dee tells me what I need to know, and never a word more."
	},
	{
		"speaker": "glitch",
		"text": "Алло? Алло? Здесь кто-нибудь есть?",
		"reveals": "russian"
	},
	{
		"speaker": "you",
		"text": "Did you hear that? It sounded Russian."
	},
	{
		"speaker": "marie",
		"text": "Then your next patron will be found in Russia."
	},
	{
		"speaker": "marie",
		"text": "Go. Finish this. And if we truly speak again... do not tell me how it ends."
	}
]

const MARIE_VICTORY := [
	{
		"speaker": "marie",
		"text": "Listen. Do you hear that?"
	},
	{
		"speaker": "you",
		"text": "Footsteps?"
	},
	{
		"speaker": "marie",
		"text": "The guards. They are coming for me."
	},
	{
		"speaker": "marie",
		"text": "You descended the whole Tower. And still, the Sacred Shuffle eludes you."
	},
	{
		"speaker": "you",
		"text": "I'm sorry."
	},
	{
		"speaker": "marie",
		"text": "Do not apologize. Begin again."
	},
	{
		"speaker": "marie",
		"text": "The loop will bring you back to the top of the Tower. Descend it again. And again, if you must. Until you find the Sacred Shuffle."
	},
	{
		"speaker": "marie",
		"text": "Do it for my lineage, so that my son's crown passes safely to his descendants."
	},
	{
		"speaker": "marie",
		"text": "And do it for yourself. You do not deserve to be trapped in this loop forever any more than I deserve that scaffold."
	},
	{
		"speaker": "marie",
		"text": "They are at the door. Promise me."
	},
	{
		"speaker": "you",
		"text": "I promise, my queen."
	}
]

const MARIE_DEFEAT := [
	{
		"speaker": "marie",
		"text": "Ah. I know that silence. It is the one that falls just before the axe."
	},
	{
		"speaker": "you",
		"text": "Is that it, then?"
	},
	{
		"speaker": "marie",
		"text": "In my end is my beginning. Shuffle, and come back to me."
	}
]


# ══════════════════════════════════════════════════════════════════════════════
#  LEO TOLSTOY — every line here is a PLACEHOLDER
# ══════════════════════════════════════════════════════════════════════════════
#
# The routing is final; the words are not, and none are translated yet.
#
#   TOLSTOY_FIRST_CALL   after floor 9 (index 1) of a run whose first two floors
#                        cost no life, the first time it happens. Meeting him
#                        unlocks his card back and compendium entry, and the
#                        tower map grows a path to the house beside it.
#   TOLSTOY_RETURN_CALL  the same moment on any later run, while he is still
#                        locked: a short reminder that the door is open.
#   TOLSTOY_CHALLENGE_WON  on winning the secret floor: he becomes a patron.
#   TOLSTOY_DEFEAT       on losing the last life on the secret floor: the run
#                        ends and he judges the player not worthy.
#   TOLSTOY_VICTORY      on winning a run he patronised.
#
# He speaks as "tolstoy" (his patron id), like Mary as "marie".

const TOLSTOY_FIRST_CALL := [
	{
		"speaker": "tolstoy",
		"text": "Алло? Ah — the line holds at last. Can you hear me?"
	},
	{
		"speaker": "you",
		"text": "You're the voice from Mary Stuart's call."
	},
	{
		"speaker": "tolstoy",
		"text": "Lev Nikolayevich Tolstoy. I have watched you descend: two floors, and not one life spent. That is rare."
	},
	{
		"speaker": "tolstoy",
		"text": "Look out of the window. Beside your tower stands a house. Its door is open to you, tonight only."
	},
	{
		"speaker": "tolstoy",
		"text": "Inside waits my game, Russian Solitaire. Every card is dealt; nothing is hidden by chance, only by patience."
	},
	{
		"speaker": "tolstoy",
		"text": "Win it, and I will stand behind you as your Time Patron. Lose every life at my table, and your descent ends there."
	},
	{
		"speaker": "you",
		"text": "And if I keep to the tower?"
	},
	{
		"speaker": "tolstoy",
		"text": "Then the door closes, and I wait for another flawless descent. The choice is yours."
	}
]

const TOLSTOY_RETURN_CALL := [
	{
		"speaker": "tolstoy",
		"text": "Two floors without a scratch, again. The door of my house is open."
	},
	{
		"speaker": "tolstoy",
		"text": "Come and play, if you think you are ready. Or keep to the tower. I am a patient man."
	}
]

const TOLSTOY_CHALLENGE_WON := [
	{
		"speaker": "tolstoy",
		"text": "Every card in its place. You have the patience I was looking for."
	},
	{
		"speaker": "tolstoy",
		"text": "From now on, call on me before a descent, and I will be your Time Patron."
	},
	{
		"speaker": "tolstoy",
		"text": "Now go back to your tower. It is still waiting for you."
	}
]

const TOLSTOY_DEFEAT := [
	{
		"speaker": "tolstoy",
		"text": "No. I was wrong about you."
	},
	{
		"speaker": "tolstoy",
		"text": "You are not worthy of my game, nor of my patronage. Not yet."
	},
	{
		"speaker": "you",
		"text": "Then I will come back."
	},
	{
		"speaker": "tolstoy",
		"text": "Descend flawlessly again, and perhaps my door will open again."
	}
]

const TOLSTOY_VICTORY := [
	{
		"speaker": "tolstoy",
		"text": "The last card is home. You played my game to the very end."
	},
	{
		"speaker": "tolstoy",
		"text": "And still the Sacred Shuffle eludes us both. Begin again, my friend. Patience is all we have."
	}
]


## Which patron's lines a conversation screen plays, by its screen name. The
## shared victory screen follows whoever patronised the run.
static func patron_for_screen(screen: String, run_patron: String) -> String:
	if screen.begins_with("marie-"):
		return "marie"
	if screen.begins_with("tolstoy-"):
		return "tolstoy"
	if screen == "victory-dialogue":
		return run_patron if run_patron in ["marie", "tolstoy"] else "johndee"
	return "johndee"
