import '../models/learning.dart';

/// Parcours CEFR : 2 unités par niveau (A1 → C1), 5 textes de Voice Shadowing par unité
/// = 10 textes par niveau. Tous les textes sont ORIGINAUX, écrits « dans le style » de séries
/// (sitcom, policier, science-fiction…), sans reprendre de dialogues de séries existantes.
const List<LearningUnit> learningUnits = [
  // ───────────────────────── A1 ─────────────────────────
  LearningUnit(
    id: 'u1', level: 'A1', number: 1,
    title: "Hello, new friend!", subtitle: 'Se présenter',
    passageTitle: 'Meet Sam',
    passage: "Hello! My name is Sam. I am from Canada, but I live in Paris now. I am a student and I study art. I have a cat and her name is Luna. I love pizza and music.",
    vocab: [Vocab('student', 'étudiant'), Vocab('live', 'habiter'), Vocab('love', 'aimer')],
    questions: [
      CompQuestion('Where is Sam from?', ['Paris', 'Canada', 'London'], 1),
      CompQuestion('What does Sam study?', ['Music', 'Art', 'Cooking'], 1),
      CompQuestion("What is the cat's name?", ['Luna', 'Lucy', 'Lola'], 0),
    ],
    seeds: [
      ShadowSeed('comedy', 'The New Neighbour', "Hi! I'm Mia, your new neighbour. Nice to meet you!"),
      ShadowSeed('school', 'First Day at School', "Good morning, class. My name is Mr Brown. Please sit down and open your books."),
      ShadowSeed('family', 'Dinner Time', "Dinner is ready! Come to the table, everyone. Today we have chicken and rice."),
      ShadowSeed('adventure', 'The Little Map', "Look! I have a map. The treasure is under the big tree near the river."),
      ShadowSeed('cooking', 'Easy Pancakes', "First, we take two eggs. Then we add some milk and flour. Mix it and cook for two minutes."),
    ],
  ),
  LearningUnit(
    id: 'u2', level: 'A1', number: 2,
    title: 'My day', subtitle: 'Ma journée',
    passageTitle: 'A Day with Emma',
    passage: "Emma wakes up at six thirty. She drinks a glass of water and eats breakfast. At eight o'clock she takes the bus to work. She works in a small bookshop. In the evening she watches a film with her brother.",
    vocab: [Vocab('wake up', 'se réveiller'), Vocab('bookshop', 'librairie'), Vocab('evening', 'soir')],
    questions: [
      CompQuestion('What time does Emma wake up?', ['Six thirty', 'Seven', 'Eight'], 0),
      CompQuestion('How does Emma go to work?', ['By car', 'By bus', 'On foot'], 1),
      CompQuestion('Where does Emma work?', ['In a bookshop', 'In a school', 'In a hospital'], 0),
    ],
    seeds: [
      ShadowSeed('medical', 'Doctor on Call', "Good morning. How are you today? Open your mouth and say aaah, please."),
      ShadowSeed('office', 'Monday Again', "It's Monday morning and I need a big cup of coffee. My boss is already in the office, and he looks very serious."),
      ShadowSeed('sport', 'The Big Match', "The ball is fast! He runs, he jumps, and he scores a goal. The crowd is happy!"),
      ShadowSeed('romance', 'A Quiet Cafe', "Excuse me, is this seat free? I really like your book. Would you like a cup of tea with me?"),
      ShadowSeed('detective', 'Where Is My Bag?', "Please help me! My red bag is not here. It has my phone, my keys and my passport inside."),
    ],
  ),
  // ───────────────────────── A2 ─────────────────────────
  LearningUnit(
    id: 'u3', level: 'A2', number: 3,
    title: 'Weekend plans', subtitle: 'Projets du week-end',
    passageTitle: 'Plans for Saturday',
    passage: "This Saturday, Lina and her friends are going to visit the old town. First, they will have lunch in a small restaurant near the river. After lunch, they are going to take photos of the beautiful buildings. In the evening, they want to go to a concert in the park. Lina hopes that it won't rain.",
    vocab: [Vocab('concert', 'concert'), Vocab('buildings', 'bâtiments'), Vocab('hopes', 'espère')],
    questions: [
      CompQuestion('Where will they have lunch?', ['Near the river', 'In the park', 'At home'], 0),
      CompQuestion('What are they going to do after lunch?', ['Go swimming', 'Take photos', 'Visit a museum'], 1),
      CompQuestion('What does Lina hope?', ["That it won't rain", 'That the concert is free', 'That the train is early'], 0),
    ],
    seeds: [
      ShadowSeed('superhero', 'A Hero in Town', "Stop right there! I saw what you did yesterday. You can't run away, because I'm much faster than you."),
      ShadowSeed('scifi', 'Mission to Mars', "Captain, we have been travelling for three weeks. The ship is working well, but we are running out of water."),
      ShadowSeed('comedy', 'The Worst Day Ever', "This morning I missed the bus, I lost my keys, and then it started to rain. I think the universe is against me today!"),
      ShadowSeed('fantasy', "The Dragon's Secret", "Long ago, a young dragon lived in a cave near the mountain. Every night he sang a sad song, because he had no friends."),
      ShadowSeed('family', "Grandma's Kitchen", "Come here, darling. Today we are making grandma's famous apple pie. Don't forget to wash your hands first."),
    ],
  ),
  LearningUnit(
    id: 'u4', level: 'A2', number: 4,
    title: 'At the restaurant', subtitle: 'Au restaurant',
    passageTitle: 'Dinner for Two',
    passage: "Tom and Sara arrived at the restaurant at seven o'clock. The waiter gave them a table by the window. Tom ordered a pizza with mushrooms, and Sara chose a green salad. They were hungry, so they also asked for some bread. At the end, Tom paid the bill and left a small tip.",
    vocab: [Vocab('waiter', 'serveur'), Vocab('bill', 'addition'), Vocab('tip', 'pourboire')],
    questions: [
      CompQuestion('What did Tom order?', ['A salad', 'A pizza with mushrooms', 'Pasta'], 1),
      CompQuestion('Where was their table?', ['By the window', 'Near the door', 'Outside'], 0),
      CompQuestion('What did Tom leave at the end?', ['His coat', 'A small tip', 'A message'], 1),
    ],
    seeds: [
      ShadowSeed('cooking', "Chef's Challenge", "Welcome to the kitchen, everyone. Today you have forty minutes to cook the best soup in the city. Ready? Go!"),
      ShadowSeed('detective', 'The Missing Painting', "The window was open and the painting was gone. Nobody heard anything last night, but there is a muddy footprint on the floor."),
      ShadowSeed('school', 'Exam Day', "Please turn off your phones and put your bags at the back of the room. You have one hour, and you can begin now."),
      ShadowSeed('adventure', 'Lost in the Jungle', "We have walked all day, and the sun is going down. If we find the river, we can follow it back to the village."),
      ShadowSeed('romance', 'The Last Train', "I almost missed the last train, but you were waiting for me. I wanted to tell you something important, and I couldn't wait until tomorrow."),
    ],
  ),
  // ───────────────────────── B1 ─────────────────────────
  LearningUnit(
    id: 'u5', level: 'B1', number: 5,
    title: 'Travel stories', subtitle: 'Récits de voyage',
    passageTitle: 'A Trip to Japan',
    passage: "Last spring, Karim travelled to Japan for the first time. He had been dreaming about the trip for years, so he planned everything carefully. In Kyoto, he visited ancient temples and tried traditional food. Although he didn't speak Japanese, local people were extremely kind and helped him whenever he was lost. He came home with hundreds of photos and a desire to return.",
    vocab: [Vocab('carefully', 'soigneusement'), Vocab('ancient', 'ancien'), Vocab('whenever', 'chaque fois que')],
    questions: [
      CompQuestion('Why did Karim plan carefully?', ['He had dreamed of the trip for years', 'He was afraid of flying', 'His boss asked him'], 0),
      CompQuestion('What did he do in Kyoto?', ['Studied Japanese', 'Visited temples and tried local food', 'Worked in a hotel'], 1),
      CompQuestion('How were the local people?', ['Cold', 'Busy', 'Kind and helpful'], 2),
    ],
    seeds: [
      ShadowSeed('detective', 'The Quiet Witness', "I have been working on this case for six months, and I have never seen anything like it. Someone wants us to look in the wrong direction."),
      ShadowSeed('scifi', 'The Last Signal', "If we send the message now, they will receive it in twelve years. Do you really think anyone will still be listening by then?"),
      ShadowSeed('medical', 'Night Shift', "The patient has been sleeping since noon, and his heart rate is finally stable. We should call his family as soon as possible."),
      ShadowSeed('comedy', 'Moving Day', "I told them I would never move again, and yet here I am, carrying a sofa up five floors. Who invented stairs anyway?"),
      ShadowSeed('fantasy', 'The Hidden Door', "When I was a child, I used to believe that a magic door was hidden behind the old library. Tonight, I think I finally found it."),
    ],
  ),
  LearningUnit(
    id: 'u6', level: 'B1', number: 6,
    title: 'Work and goals', subtitle: 'Travail et objectifs',
    passageTitle: 'A New Job',
    passage: "Nadia has just started a new job as a graphic designer in a small company. At first, she felt nervous because everything was unfamiliar. However, her colleagues have been very supportive, and she is learning quickly. Her main goal this year is to lead her own project. If she works hard, she will probably get that chance in the autumn.",
    vocab: [Vocab('colleagues', 'collègues'), Vocab('supportive', 'bienveillant'), Vocab('goal', 'objectif')],
    questions: [
      CompQuestion("What is Nadia's job?", ['Teacher', 'Graphic designer', 'Journalist'], 1),
      CompQuestion('How are her colleagues?', ['Supportive', 'Strict', 'Distant'], 0),
      CompQuestion('What is her main goal this year?', ['To change company', 'To lead her own project', 'To travel abroad'], 1),
    ],
    seeds: [
      ShadowSeed('office', 'The Big Presentation', "Good morning, everyone. Thank you for coming. I'd like to show you how our sales have grown over the last three months."),
      ShadowSeed('sport', 'Final Minute', "There are only ten seconds left, and we are one point behind. Pass me the ball, and I promise I won't miss."),
      ShadowSeed('superhero', 'Ordinary Days', "Nobody in this city knows who I really am. During the day I'm an accountant, but when the sun goes down, everything changes."),
      ShadowSeed('school', "The Teacher's Advice", "Mistakes are not the end of the world. If you never make any, it means you are not trying anything new."),
      ShadowSeed('cooking', 'Bake-Off Finale', "My cake has been in the oven for forty minutes, and I'm starting to panic. If it collapses, I will have nothing to show the judges."),
    ],
  ),
  // ───────────────────────── B2 ─────────────────────────
  LearningUnit(
    id: 'u7', level: 'B2', number: 7,
    title: 'Tech and life', subtitle: 'Technologie et quotidien',
    passageTitle: 'Living Online',
    passage: "Over the past decade, smartphones have transformed the way we work, shop and communicate. Although they make life more convenient, many people admit they struggle to disconnect. Some researchers claim that constant notifications reduce our ability to concentrate. As a result, a growing number of companies encourage employees to switch off their devices after working hours.",
    vocab: [Vocab('struggle', 'avoir du mal'), Vocab('notifications', 'notifications'), Vocab('encourage', 'encourager')],
    questions: [
      CompQuestion('What have smartphones changed?', ['Only how we shop', 'How we work, shop and communicate', 'Only how we travel'], 1),
      CompQuestion('What do some researchers claim?', ['Notifications reduce concentration', 'Phones improve memory', 'Emails are useless'], 0),
      CompQuestion('What do more companies encourage?', ['Working at night', 'Buying new devices', 'Switching off devices after hours'], 2),
    ],
    seeds: [
      ShadowSeed('scifi', 'Artificial Minds', "The machine can learn faster than any human, but it has never experienced a single day of real life. Is that an advantage or a weakness?"),
      ShadowSeed('office', 'Open-Plan Chaos', "I understand that the deadline has been moved forward, but nobody informed my team. Had we known earlier, we would have organised our week differently."),
      ShadowSeed('detective', 'Cold Trail', "The suspect, who claimed to be abroad, was seen on camera near the bank. Unless he has a twin, his story simply doesn't add up."),
      ShadowSeed('medical', 'Emergency Room', "Despite the long night, the surgeon stayed calm. She explained the risks clearly to the family, and then she went back into the operating room."),
      ShadowSeed('comedy', 'The Smart Fridge', "My fridge is now connected to the internet, and it sends me messages about my eating habits. Apparently, even my appliances are judging me."),
    ],
  ),
  LearningUnit(
    id: 'u8', level: 'B2', number: 8,
    title: 'City life debate', subtitle: 'Débat sur la vie en ville',
    passageTitle: 'City or Countryside?',
    passage: "Living in a big city offers endless opportunities, from career prospects to cultural events. On the other hand, the cost of housing and the constant noise can be exhausting. Many young professionals are now moving to smaller towns, where they can work remotely and enjoy a calmer lifestyle. Nevertheless, others argue that nothing replaces the energy of a vibrant city.",
    vocab: [Vocab('prospects', 'perspectives'), Vocab('exhausting', 'épuisant'), Vocab('vibrant', 'vibrant')],
    questions: [
      CompQuestion('What can be exhausting in cities?', ['Public transport only', 'Housing costs and noise', 'Lack of events'], 1),
      CompQuestion('Why are some professionals moving to smaller towns?', ['They can work remotely and live calmly', 'They earn more money', 'There are more museums'], 0),
      CompQuestion('What do some people say about big cities?', ['They are boring', 'They are cheaper', 'Nothing replaces their energy'], 2),
    ],
    seeds: [
      ShadowSeed('fantasy', 'The Last Kingdom', "The king had ruled for forty years, yet he had never left the castle. When the war finally reached his gates, he realised how little he knew about his own people."),
      ShadowSeed('romance', 'Second Chances', "I'm not asking you to forget what happened. All I'm asking is that you give me one more opportunity to prove that I've changed."),
      ShadowSeed('sport', 'Underdogs', "Nobody believed that our small team could reach the final. Yet here we are, and whatever happens tonight, we have already made history."),
      ShadowSeed('adventure', 'The Frozen Pass', "If the weather hadn't turned so quickly, we would have crossed the mountain by now. We must find shelter before the storm hits."),
      ShadowSeed('superhero', 'Power and Choice', "Having extraordinary abilities doesn't make me a hero. What matters is what I decide to do with them when nobody is watching."),
    ],
  ),
  // ───────────────────────── C1 ─────────────────────────
  LearningUnit(
    id: 'u9', level: 'C1', number: 9,
    title: 'Global challenges', subtitle: 'Défis mondiaux',
    passageTitle: 'Rethinking Energy',
    passage: "The transition to renewable energy is widely regarded as indispensable, yet it remains fraught with obstacles. Critics point out that infrastructure upgrades demand colossal investment, while supporters stress that inaction would prove far costlier in the long run. Interestingly, several countries have already surpassed their targets, demonstrating that ambitious policies, coupled with public backing, can deliver tangible results.",
    vocab: [Vocab('fraught with', 'semé de'), Vocab('colossal', 'colossal'), Vocab('tangible', 'tangible')],
    questions: [
      CompQuestion('How is the transition to renewables described?', ['Easy and cheap', 'Indispensable but full of obstacles', 'Unnecessary'], 1),
      CompQuestion('What do supporters stress?', ['Inaction would be costlier', 'Investment is pointless', 'Targets are unrealistic'], 0),
      CompQuestion('What have several countries shown?', ['Policies never work', 'Targets are impossible', 'Ambitious policies with public backing can work'], 2),
    ],
    seeds: [
      ShadowSeed('detective', 'The Perfect Alibi', "Not only did he have a flawless alibi, but every witness confirmed it. Hardly anyone would have suspected that the clock in the hallway had been tampered with."),
      ShadowSeed('scifi', 'Beyond the Horizon', "Should the experiment succeed, humanity will no longer be confined to a single planet. Then again, nobody can predict what we might awaken out there."),
      ShadowSeed('medical', 'The Hard Conversation', "Delivering difficult news is never routine. What patients remember most is not the diagnosis itself, but whether they felt genuinely listened to."),
      ShadowSeed('office', 'The Takeover', "Rumours of a merger have been circulating for weeks, and morale is plummeting. Rarely have I seen a leadership team so reluctant to speak plainly."),
      ShadowSeed('comedy', 'Existential Monday', "I wish I had paid more attention in my twenties, when I swore that I would never become the person who says it was better in my day."),
    ],
  ),
  LearningUnit(
    id: 'u10', level: 'C1', number: 10,
    title: 'Culture and identity', subtitle: 'Culture et identité',
    passageTitle: 'Between Two Worlds',
    passage: "Growing up between two cultures can be both enriching and disorienting. Individuals often find themselves translating not only words, but also humour, etiquette and unspoken expectations. Over time, many learn to embrace this duality as a strength rather than a source of conflict. Belonging, in the end, is less about where you come from than about where you feel understood.",
    vocab: [Vocab('enriching', 'enrichissant'), Vocab('disorienting', 'déstabilisant'), Vocab('belonging', 'appartenance')],
    questions: [
      CompQuestion('What do people often translate?', ['Only words', 'Words, humour, etiquette and expectations', 'Only recipes'], 1),
      CompQuestion('How do many learn to see this duality?', ['As a strength', 'As a weakness', 'As a mistake'], 0),
      CompQuestion('What is belonging about, according to the text?', ['Where you were born', 'Where you feel understood', 'Where you work'], 1),
    ],
    seeds: [
      ShadowSeed('fantasy', 'The Weight of the Crown', "It is a peculiar burden to be admired by people who have never known you. The crown does not make you wise; it merely makes your mistakes louder."),
      ShadowSeed('romance', 'Letters Never Sent', "Had I found the courage to speak sooner, we might have spared ourselves years of silence. Still, I'd rather say it late than never."),
      ShadowSeed('adventure', 'Edge of the World', "No sooner had we reached the summit than the clouds rolled in. Whatever lay ahead, we agreed that turning back was no longer an option."),
      ShadowSeed('superhero', 'The Price of Heroism', "Everyone celebrates the rescue, yet nobody asks what it costs the one who carries it. Courage, I've learned, is mostly exhaustion in disguise."),
      ShadowSeed('school', 'The Last Lecture', "Learning is not about storing facts; it is about becoming curious. If you leave this room asking better questions than when you entered, I have done my job."),
    ],
  ),
];

List<LearningUnit> unitsForLevel(String level) =>
    learningUnits.where((u) => u.level == level).toList();

/// Les 10 textes de Voice Shadowing d'un niveau.
List<ShadowText> shadowingForLevel(String level) =>
    [for (final u in unitsForLevel(level)) ...u.shadowing];
