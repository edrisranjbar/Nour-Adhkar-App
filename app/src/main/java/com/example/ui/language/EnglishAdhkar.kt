package com.example.ui.language

import com.example.data.model.ADMIN_DHIKR_ID_OFFSET
import com.example.data.model.DhikrItem

internal data class EnglishDhikr(val name: String, val meaning: String)

internal fun DhikrItem.english(language: AppLanguage): EnglishDhikr? {
    if (language != AppLanguage.ENGLISH) return null
    return EnglishAdhkar.lookup(this)
}

internal fun DhikrItem.meaning(language: AppLanguage): String? =
    if (language.showPersianTranslation) persianTranslation.takeIf { it.isNotBlank() }
    else english(language)?.meaning

// IDs repeat between collections. Match the actual recitation so that a changed text
// cannot inherit an unrelated meaning. Published entries may have a more specific name.
internal object EnglishAdhkar {
    fun lookup(item: DhikrItem): EnglishDhikr? =
        published[item.id - ADMIN_DHIKR_ID_OFFSET]?.takeIf { it.first == item.arabicText }?.second
            ?: recitations[item.arabicText]

    private val recitations = mapOf(
        "اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ۚ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ ۚ لَّهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ ۗ مَن ذَا الَّذِي يَشْفَعُ عِندَهُ إِلَّا بِإِذْنِهِ ۚ يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ ۖ وَلَا يُحِيطُونَ بِشَيْءٍ مِّنْ عِلْمِهِ إِلَّا بِمَا شَاءَ ۚ وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ والْأَرْضَ ۖ وَلَا يَئُودُهُ حِفْظُهُمَا ۚ وَهُوَ الْعَلِيُّ الْعَظِيمُ" to EnglishDhikr(
            "The Throne Verse (Ayat al-Kursi)",
            "Allah alone is worthy of worship, the Ever-Living, the Sustainer of all. Neither drowsiness nor sleep overtakes Him. Everything in the heavens and on earth belongs to Him. Who can intercede with Him without His permission? He knows what lies ahead of them and what lies behind them. They grasp nothing of His knowledge except what He wills. His Kursi encompasses the heavens and the earth, and guarding them both never tires Him. He is the Most High, the Magnificent."
        ),
        "قُلْ هُوَ اللَّهُ أَحَدٌ ۝١ اللَّهُ الصَّمَدُ ۝٢ لَمْ يَلِدْ وَلَمْ يُولَدْ ۝٣ وَلَمْ يَكُن لَّهُ كُفُوًا أَحَدٌ ۝٤" to EnglishDhikr(
            "Surah Al-Ikhlas",
            "Say, “He is Allah, the One. Allah, on whom all depend. He neither begets nor was born, and no one is equal to Him.”"
        ),
        "قُلْ أَعُوذُ بِرَبِّ الْفَلَقِ ۝١ مِن شَرِّ مَا خَلَقَ ۝٢ وَمِن شَرِّ غَاسِقٍ إِذَا وَقَبَ ۝٣ وَمِن شَرِّ النَّفَّاثَاتِ فِي الْعُقَدِ ۝٤ وَمِن شَرِّ حَاسِدٍ إِذَا حَسَدَ ۝٥" to EnglishDhikr(
            "Surah Al-Falaq",
            "Say, “I seek refuge in the Lord of daybreak from the evil of what He created, from the evil of darkness as it settles, from the evil of those who blow on knots, and from the evil of an envious person when they envy.”"
        ),
        "قُلْ أَعُوذُ بِرَبِّ النَّاسِ ۝١ مَلِكِ النَّاسِ ۝٢ إِلَٰهِ النَّاسِ ۝٣ مِن شَرِّ الْوَسْوَاسِ الْخَنَّاسِ ۝٤ الَّذِي يُوَسْوِسُ فِي صُدُورِ النَّاسِ ۝٥ مِنَ الْجِنَّةِ وَالنَّاسِ ۝٦" to EnglishDhikr(
            "Surah An-Nas",
            "Say, “I seek refuge in the Lord of humankind, the King of humankind, the God of humankind, from the evil of the whisperer who withdraws, who whispers into people’s hearts, whether from among jinn or humans.”"
        ),
        "أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ. رَبِّ أَسْأَلُكَ خَيْرَ مَا فِي هَذَا الْيَوْمِ وَخَيْرَ مَا بَعْدَهُ، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِي هَذَا الْيَوْمِ وَشَرِّ مَا بَعْدَهُ، رَبِّ أَعُوذُ بِكَ مِنَ الْكَسَلِ، وَسُوءِ الْكِبَرِ، رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ فِي النَّارِ وَعَذَابٍ فِي الْقَبْرِ" to EnglishDhikr(
            "Seeking the good of the day",
            "Morning has come, and all sovereignty belongs to Allah. All praise belongs to Allah. There is no god but Allah alone, without partner. His is all dominion and all praise, and He has power over everything. My Lord, I ask You for the good of this day and what follows it. I seek refuge in You from the evil of this day and what follows it. My Lord, I seek refuge in You from laziness and the hardships of old age. My Lord, I seek refuge in You from punishment in the Fire and in the grave."
        ),
        "اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ وَإِلَيْكَ النُّشُورُ" to EnglishDhikr(
            "By Your will we reach the morning",
            "O Allah, by Your will we reach the morning and the evening, by Your will we live and die, and to You we will be raised."
        ),
        "اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ" to EnglishDhikr(
            "The foremost prayer for forgiveness",
            "O Allah, You are my Lord. There is no god but You. You created me and I am Your servant. I keep my covenant and promise to You as best I can. I seek refuge in You from the evil I have done. I acknowledge Your blessings upon me and admit my sin. Forgive me, for no one forgives sins but You."
        ),
        "بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ" to EnglishDhikr(
            "Protection in Allah’s name",
            "In the name of Allah, with whose name nothing on earth or in heaven can cause harm. He is the All-Hearing, the All-Knowing."
        ),
        "رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا" to EnglishDhikr(
            "Contentment with faith",
            "I am content with Allah as my Lord, Islam as my religion and Muhammad, peace and blessings be upon him, as my prophet."
        ),
        "يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ أَصْلِحْ لِي شَأْنِي كُلَّهُ وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ" to EnglishDhikr(
            "Seeking help through Allah’s mercy",
            "O Ever-Living, Sustainer of all, I seek help through Your mercy. Set all my affairs right and do not leave me to myself even for the blink of an eye."
        ),
        "اللَّهُمَّ إِنِّي أَصْبَحْتُ أُشْهِدُكَ، وَأُشْهِدُ حَمَلَةَ عَرْشِكَ، وَمَلَائِكَتَكَ، وَجَمِيعَ خَلْقِكَ، أَنَّكَ أَنْتَ اللَّهُ لَا إِلَهَ إِلَّا أَنْتَ وَحْدَكَ لَا شَرِيكَ لَكَ، وَأَنَّ مُحَمَّدًا عَبْدُكَ وَرَسُولُكَ" to EnglishDhikr(
            "Morning testimony of faith",
            "O Allah, this morning I call You, the bearers of Your Throne, Your angels and all Your creation to witness that You are Allah. There is no god but You alone, without partner, and Muhammad is Your servant and messenger."
        ),
        "اللَّهُمَّ مَا أَصْبَحَ بِي مِنْ نِعْمَةٍ أَوْ بِأَحَدٍ مِنْ خَلْقِكَ، فَمِنْكَ وَحْدَكَ لَا شَرِيكَ لَكَ، فَلَكَ الْحَمْدُ وَلَكَ الشُّكْرُ" to EnglishDhikr(
            "Gratitude in the morning",
            "O Allah, every blessing that I or any of Your creatures have received this morning comes from You alone, without partner. All praise and thanks belong to You."
        ),
        "اللَّهُمَّ عَافِنِي فِي بَدَنِي، اللَّهُمَّ عَافِنِي فِي سَمْعِي، اللَّهُمَّ عَافِنِي فِي بَصَرِي، لَا إِلَهَ إِلَّا أَنْتَ. اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْكُفْرِ وَالْفَقْرِ، وَأَعُوذُ بِكَ مِنْ عَذَابِ الْقَبْرِ، لَا إِلَهَ إِلَّا أَنْتَ" to EnglishDhikr(
            "Health and protection",
            "O Allah, grant me health in my body, my hearing and my sight. There is no god but You. O Allah, I seek refuge in You from disbelief and poverty, and from punishment in the grave. There is no god but You."
        ),
        "اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي الدُّنْيَا وَالْآخِرَةِ، اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي دِينِي وَدُنْيَايَ وَأَهْلِي وَمَالِي، اللَّهُمَّ اسْتُرْ عَوْرَاتِي وَآمِنْ رَوْعَاتِي، اللَّهُمَّ احْفَظْنِي مِنْ بَيْنِ يَدَيَّ وَمِنْ خَلْفِي وَعَنْ يَمِينِي وَعَنْ شِمَالِي وَمِنْ فَوْقِي، وَأَعُوذُ بِعَظَمَتِكَ أَنْ أُغْتَالَ مِنْ تَحْتِي" to EnglishDhikr(
            "Pardon and well-being",
            "O Allah, I ask You for pardon and well-being in this life and the Hereafter. O Allah, I ask You for pardon and well-being in my faith, my worldly affairs, my family and my wealth. O Allah, conceal my faults and calm my fears. O Allah, guard me from in front and behind, from my right and left and from above. I seek refuge in Your greatness from being taken unawares from below."
        ),
        "اللَّهُمَّ عَالِمَ الْغَيْبِ وَالشَّهَادَةِ، فَاطِرَ السَّمَاوَاتِ وَالْأَرْضِ، رَبَّ كُلِّ شَيْءٍ وَمَلِيكَهُ، أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا أَنْتَ، أَعُوذُ بِكَ مِنْ شَرِّ نَفْسِي وَمِنْ شَرِّ الشَّيْطَانِ وَشِرْكِهِ، وَأَنْ أَقْتَرِفَ عَلَى نَفْسِي سُوءًا أَوْ أَجُرَّهُ إِلَى مُسْلِمٍ" to EnglishDhikr(
            "Protection from evil and temptation",
            "O Allah, Knower of the unseen and the seen, Originator of the heavens and the earth, Lord and Sovereign of all things, I bear witness that there is no god but You. I seek refuge in You from the evil within me, from Satan’s evil and his traps, and from doing harm to myself or bringing it upon another Muslim."
        ),
        "أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ رَبِّ الْعَالَمِينَ، اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَ هَذَا الْيَوْمِ، فَتْحَهُ وَنَصْرَهُ وَنُورَهُ وَبَرَكَتَهُ وَهُدَاهُ، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِيهِ وَشَرِّ مَا بَعْدَهُ" to EnglishDhikr(
            "Blessings for the day",
            "Morning has come, and all sovereignty belongs to Allah, Lord of all worlds. O Allah, I ask You for the good of this day, its success, victory, light, blessings and guidance. I seek refuge in You from the evil in it and the evil that follows it."
        ),
        "أَصْبَحْنَا عَلَى فِطْرَةِ الْإِسْلَامِ، وَعَلَى كَلِمَةِ الْإِخْلَاصِ، وَعَلَى دِينِ نَبِيِّنَا مُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ، وَعَلَى مِلَّةِ أَبِينَا إِبْرَاهِيمَ حَنِيفًا مُسْلِمًا وَمَا كَانَ مِنَ الْمُشْرِكِينَ" to EnglishDhikr(
            "Beginning the day in faith",
            "We enter the morning true to the natural faith of Islam, the declaration of sincere devotion, the religion of our Prophet Muhammad, peace and blessings be upon him, and the way of our father Abraham, who devoted himself to Allah alone, submitted to Him and was never among those who associated partners with Him."
        ),
        "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ" to EnglishDhikr(
            "Glory and praise",
            "Glory and praise be to Allah."
        ),
        "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ" to EnglishDhikr(
            "Allah’s oneness and sovereignty",
            "There is no god but Allah alone, without partner. His is all dominion and all praise, and He has power over everything."
        ),
        "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ، وَمِدَادَ كَلِمَاتِهِ" to EnglishDhikr(
            "Praise beyond measure",
            "Glory and praise be to Allah, as many times as the number of His creatures, as much as pleases Him, as great as the weight of His Throne and as vast as the ink of His words."
        ),
        "اللَّهُمَّ إِنِّي أَسْأَلُكَ عِلْمًا نَافِعًا، وَرِزْقًا طَيِّبًا، وَعَمَلًا مُتَقَبَّلًا" to EnglishDhikr(
            "Beneficial knowledge",
            "O Allah, I ask You for beneficial knowledge, wholesome provision and deeds that You accept."
        ),
        "اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ" to EnglishDhikr(
            "Blessings upon the Prophet",
            "O Allah, send blessings and peace upon our Prophet Muhammad."
        ),
        "أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ" to EnglishDhikr(
            "Forgiveness and repentance",
            "I seek Allah’s forgiveness and turn to Him in repentance."
        ),
        "حَسْبِيَ اللَّهُ لَا إِلَهَ إِلَّا هُوَ ۖ عَلَيْهِ تَوَكَّلْتُ ۖ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ" to EnglishDhikr(
            "Trust in Allah",
            "Allah is enough for me. There is no god but Him. I put my trust in Him, and He is the Lord of the mighty Throne."
        ),
        "اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ۚ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ ۚ لَّهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ ۗ مَن ذَا الَّذِي يَشْفَعُ عِندَهُ إِلَّا بِإِذْنِهِ ۚ يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ ۖ وَلَا يُحِيطُونَ بِشَيْءٍ مِّنْ عِلْمِهِ إِلَّا بِمَا شَاءَ ۚ وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ وَالْأَرْضَ ۖ وَلَا يَئُودُهُ حِفْظُهُمَا ۚ وَهُوَ الْعَلِيُّ الْعَظِيمُ" to EnglishDhikr(
            "The Throne Verse (Ayat al-Kursi)",
            "Allah alone is worthy of worship, the Ever-Living, the Sustainer of all. Neither drowsiness nor sleep overtakes Him. Everything in the heavens and on earth belongs to Him. Who can intercede with Him without His permission? He knows what lies ahead of them and what lies behind them. They grasp nothing of His knowledge except what He wills. His Kursi encompasses the heavens and the earth, and guarding them both never tires Him. He is the Most High, the Magnificent."
        ),
        "أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ. رَبِّ أَسْأَلُكَ خَيْرَ مَا فِي هَذِهِ اللَّيْلَةِ وَخَيْرَ مَا بَعْدَهَا، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِي هَذِهِ اللَّيْلَةِ وَشَرِّ مَا بَعْدَهَا، رَبِّ أَعُوذُ بِكَ مِنَ الْكَسَلِ، وَسُوءِ الْكِبَرِ، رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ فِي النَّارِ وَعَذَابٍ فِي الْقَبْرِ" to EnglishDhikr(
            "Seeking the good of the night",
            "Evening has come, and all sovereignty belongs to Allah. All praise belongs to Allah. There is no god but Allah alone, without partner. His is all dominion and all praise, and He has power over everything. My Lord, I ask You for the good of this night and what follows it. I seek refuge in You from the evil of this night and what follows it. My Lord, I seek refuge in You from laziness and the hardships of old age. My Lord, I seek refuge in You from punishment in the Fire and in the grave."
        ),
        "اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ وَإِلَيْكَ الْمَصِيرُ" to EnglishDhikr(
            "By Your will we reach the evening",
            "O Allah, by Your will we reach the evening and the morning, by Your will we live and die, and to You we return."
        ),
        "اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلقتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ" to EnglishDhikr(
            "The foremost prayer for forgiveness",
            "O Allah, You are my Lord. There is no god but You. You created me and I am Your servant. I keep my covenant and promise to You as best I can. I seek refuge in You from the evil I have done. I acknowledge Your blessings upon me and admit my sin. Forgive me, for no one forgives sins but You."
        ),
        "أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ" to EnglishDhikr(
            "Refuge in Allah’s words",
            "I seek refuge in Allah’s perfect words from the evil of what He created."
        ),
        "اللَّهُمَّ إِنِّي أَمْسَيْتُ أُشْهِدُكَ، وَأُشْهِدُ حَمَلَةَ عَرْشِكَ، وَمَلَائِكَتَكَ، وَجَمِيعَ خَلْقِكَ، أَنَّكَ أَنْتَ اللَّهُ لَا إِلَهَ إِلَّا أَنْتَ وَحْدَكَ لَا شَرِيكَ لَكَ، وَأَنَّ مُحَمَّدًا عَبْدُكَ وَرَسُولُكَ" to EnglishDhikr(
            "Evening testimony of faith",
            "O Allah, this evening I call You, the bearers of Your Throne, Your angels and all Your creation to witness that You are Allah. There is no god but You alone, without partner, and Muhammad is Your servant and messenger."
        ),
        "اللَّهُمَّ مَا أَمْسَى بِي مِنْ نِعْمَةٍ أَوْ بِأَحَدٍ مِنْ خَلْقِكَ، فَمِنْكَ وَحْدَكَ لَا شَرِيكَ لَكَ، فَلَكَ الْحَمْدُ وَلَكَ الشُّكْرُ" to EnglishDhikr(
            "Gratitude in the evening",
            "O Allah, every blessing that I or any of Your creatures have received this evening comes from You alone, without partner. All praise and thanks belong to You."
        ),
        "يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ، أَصْلِحْ لِي شَأْنِي كُلَّهُ، وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ" to EnglishDhikr(
            "Seeking help through Allah’s mercy",
            "O Ever-Living, Sustainer of all, I seek help through Your mercy. Set all my affairs right and do not leave me to myself even for the blink of an eye."
        ),
        "أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ رَبِّ الْعَالَمِينَ، اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَ هَذِهِ اللَّيْلَةِ، فَتْحَهَا وَنَصْرَهَا وَنُورَهَا وَبَرَكَتَهَا وَهُدَاهَا، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِيهَا وَشَرِّ مَا بَعْدَهَا" to EnglishDhikr(
            "Blessings for the night",
            "Evening has come, and all sovereignty belongs to Allah, Lord of all worlds. O Allah, I ask You for the good of this night, its success, victory, light, blessings and guidance. I seek refuge in You from the evil in it and the evil that follows it."
        ),
        "أَمْسَيْنَا عَلَى فِطْرَةِ الْإِسْلَامِ، وَعَلَى كَلِمَةِ الْإِخْلَاصِ، وَعَلَى دِينِ نَبِيِّنَا مُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ، وَعَلَى مِلَّةِ أَبِينَا إِبْرَاهِيمَ حَنِيفًا مُسْلِمًا وَمَا كَانَ مِنَ الْمُشْرِكِينَ" to EnglishDhikr(
            "Beginning the evening in faith",
            "We enter the evening true to the natural faith of Islam, the declaration of sincere devotion, the religion of our Prophet Muhammad, peace and blessings be upon him, and the way of our father Abraham, who devoted himself to Allah alone, submitted to Him and was never among those who associated partners with Him."
        ),
        "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ" to EnglishDhikr(
            "Allah’s oneness and sovereignty",
            "There is no god but Allah alone, without partner. His is all dominion and all praise, and He has power over everything."
        ),
        "لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ" to EnglishDhikr(
            "Strength through Allah",
            "There is no power or strength except through Allah."
        ),
        "سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ" to EnglishDhikr(
            "Four words of remembrance",
            "Glory be to Allah. All praise belongs to Allah. There is no god but Allah. Allah is the Greatest."
        ),
        "اللَّهُمَّ اكْفِنِي بِحَلَالِكَ عَنْ حَرَامِكَ، وَأَغْنِنِي بِفَضْلِكَ عَمَّنْ سِوَاكَ" to EnglishDhikr(
            "Lawful provision and freedom from debt",
            "O Allah, grant me enough of what You have permitted to keep me from what You have forbidden. By Your grace, free me from needing anyone but You."
        ),
        "ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوقُ وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ" to EnglishDhikr(
            "After breaking the fast",
            "The thirst has gone, the veins are replenished and the reward is assured, if Allah wills."
        ),
        "اللَّهُمَّ إِنِّي لَكَ صُمْتُ وَبِكَ آمَنْتُ وَعَلَى رِزْقِكَ أَفْطَرْتُ" to EnglishDhikr(
            "Breaking the fast",
            "O Allah, I fasted for You, believed in You and broke my fast with what You provided."
        ),
        "اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي" to EnglishDhikr(
            "Seeking pardon on the Night of Decree",
            "O Allah, You are ever pardoning and You love to pardon, so pardon me."
        ),
        "وَبِصَوْمِ غَدٍ نَوَيْتُ مِنْ شَهْرِ رَمَضَانَ" to EnglishDhikr(
            "Intention to fast",
            "I intend to fast tomorrow in the month of Ramadan."
        ),
        "أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ، أَسْتَغْفِرُ اللَّهَ، أَسْأَلُكَ الْجَنَّةَ وَأَعُوذُ بِكَ مِنَ النَّارِ" to EnglishDhikr(
            "Seeking Paradise",
            "I bear witness that there is no god but Allah. I seek Allah’s forgiveness. I ask You for Paradise and seek refuge in You from the Fire."
        ),
        "الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ" to EnglishDhikr(
            "Upon waking",
            "All praise belongs to Allah, who gave us life after causing us to die, and to Him we will be raised."
        ),
        "اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْخُبُثِ وَالْخَبَائِثِ" to EnglishDhikr(
            "Before entering the restroom",
            "O Allah, I seek refuge in You from male and female devils."
        ),
        "غُفْرَانَكَ" to EnglishDhikr(
            "Leaving the restroom",
            "I ask Your forgiveness."
        ),
        "الْحَمْدُ لِلَّهِ الَّذِي كَسَانِي هَذَا وَرَزَقَنِيهِ مِنْ غَيْرِ حَوْلٍ مِنِّي وَلَا قُوَّةٍ" to EnglishDhikr(
            "Getting dressed",
            "All praise belongs to Allah, who clothed me in this and provided it for me without any power or strength on my part."
        ),
        "اللَّهُمَّ لَكَ الْحَمْدُ أَنْتَ كَسَوْتَنِيهِ، أَسْأَلُكَ مِنْ خَيْرِهِ وَخَيْرِ مَا صُنِعَ لَهُ، وَأَعُوذُ بِكَ مِنْ شَرِّهِ وَشَرِّ مَا صُنِعَ لَهُ" to EnglishDhikr(
            "Putting on new clothes",
            "O Allah, all praise belongs to You. You have clothed me in this. I ask You for its good and the good of what it was made for. I seek refuge in You from its evil and the evil of what it was made for."
        ),
        "بِسْمِ اللَّهِ" to EnglishDhikr(
            "Before eating",
            "In the name of Allah."
        ),
        "بِسْمِ اللَّهِ فِي أَوَّلِهِ وَآخِرِهِ" to EnglishDhikr(
            "When you forget to say Bismillah",
            "In the name of Allah at the beginning and at the end."
        ),
        "الْحَمْدُ لِلَّهِ الَّذِي أَطْعَمَنِي هَذَا وَرَزَقَنِيهِ مِنْ غَيْرِ حَوْلٍ مِنِّي وَلَا قُوَّةٍ" to EnglishDhikr(
            "After eating",
            "All praise belongs to Allah, who fed me this and provided it for me without any power or strength on my part."
        ),
        "بِسْمِ اللَّهِ، تَوَكَّلْتُ عَلَى اللَّهِ، وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ" to EnglishDhikr(
            "Leaving home",
            "In the name of Allah. I put my trust in Allah. There is no power or strength except through Allah."
        ),
        "بِسْمِ اللَّهِ وَلَجْنَا، وَبِسْمِ اللَّهِ خَرَجْنَا، وَعَلَى رَبِّنَا تَوَكَّلْنَا" to EnglishDhikr(
            "Entering home",
            "In the name of Allah we enter, and in the name of Allah we leave. In Allah, our Lord, we put our trust."
        ),
        "اللَّهُمَّ افْتَحْ لِي أَبْوَابَ رَحْمَتِكَ" to EnglishDhikr(
            "Entering the mosque",
            "O Allah, open the doors of Your mercy for me."
        ),
        "اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنْ فَضْلِكَ" to EnglishDhikr(
            "Leaving the mosque",
            "O Allah, I ask You for Your bounty."
        ),
        "وَأَنَا أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، وَأَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُولُهُ، رَضِيتُ بِاللَّهِ رَبًّا، وَبِمُحَمَّدٍ رَسُولًا، وَبِالْإِسْلَامِ دِينًا" to EnglishDhikr(
            "Testimony during the adhan",
            "I too bear witness that there is no god but Allah alone, without partner, and that Muhammad is His servant and messenger. I am content with Allah as my Lord, Muhammad as my messenger and Islam as my religion."
        ),
        "اللَّهُمَّ رَبَّ هَذِهِ الدَّعْوَةِ التَّامَّةِ، وَالصَّلَاةِ الْقَائِمَةِ، آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ، وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ" to EnglishDhikr(
            "After the adhan",
            "O Allah, Lord of this perfect call and the prayer about to begin, grant Muhammad the rank of al-Wasilah and distinction, and raise him to the praised station You promised him."
        ),
        "أَسْتَغْفِرُ اللَّهَ" to EnglishDhikr(
            "Seeking forgiveness",
            "I seek Allah’s forgiveness."
        ),
        "اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ" to EnglishDhikr(
            "Peace after prayer",
            "O Allah, You are Peace and all peace comes from You. Blessed are You, Lord of majesty and honor."
        ),
        "سُبْحَانَ اللَّهِ" to EnglishDhikr(
            "Glorifying Allah",
            "Glory be to Allah."
        ),
        "الْحَمْدُ لِلَّهِ" to EnglishDhikr(
            "Praising Allah",
            "All praise belongs to Allah."
        ),
        "اللَّهُ أَكْبَرُ" to EnglishDhikr(
            "Declaring Allah’s greatness",
            "Allah is the Greatest."
        ),
        "بِسْمِ اللَّهِ، الْحَمْدُ لِلَّهِ، سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ، وَإِنَّا إِلَى رَبِّنَا لَمُنْقَلِبُونَ" to EnglishDhikr(
            "Boarding a vehicle",
            "In the name of Allah. All praise belongs to Allah. Glory be to the One who made this available to us, for we could never have mastered it ourselves. To our Lord we will surely return."
        ),
        "اللَّهُمَّ إِنَّا نَسْأَلُكَ فِي سَفَرِنَا هَذَا الْبِرَّ وَالتَّقْوَى، وَمِنَ الْعَمَلِ مَا تَرْضَى، اللَّهُمَّ هَوِّنْ عَلَيْنَا سَفَرَنَا هَذَا وَاطْوِ عَنَّا بُعْدَهُ، اللَّهُمَّ أَنْتَ الصَّاحِبُ فِي السَّفَرِ وَالْخَلِيفَةُ فِي الْأَهْلِ، اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ وَعْثَاءِ السَّفَرِ وَكَآبَةِ الْمَنْظَرِ وَسُوءِ الْمُنْقَلَبِ فِي الْمَالِ وَالْأَهْلِ" to EnglishDhikr(
            "Setting out on a journey",
            "O Allah, on this journey we ask You for righteousness, mindfulness of You and deeds that please You. O Allah, make this journey easy for us and shorten its distance. O Allah, You are our companion on the journey and the guardian of our families at home. O Allah, I seek refuge in You from the hardships of travel, distressing sights and returning to misfortune in my possessions or family."
        ),
        "آيِبُونَ، تَائِبُونَ، عَابِدُونَ، لِرَبِّنَا حَامِدُونَ" to EnglishDhikr(
            "Returning from a journey",
            "We return, turning in repentance, worshipping and praising our Lord."
        ),
        "لَا إِلَهَ إِلَّا اللَّهُ الْوَاحِدُ الْقَهَّارُ، رَبُّ السَّمَاوَاتِ وَالْأَرْضِ وَمَا بَيْنَهُمَا الْعَزِيزُ الْغَفَّارُ" to EnglishDhikr(
            "Restlessness at night",
            "There is no god but Allah, the One, the All-Prevailing, Lord of the heavens, the earth and everything between them, the Almighty, the Ever-Forgiving."
        ),
        "بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا" to EnglishDhikr(
            "Before sleep",
            "In Your name, O Allah, I die and I live."
        ),
        "اللَّهُمَّ قِنِي عَذَابَكَ يَوْمَ تَبْعَثُ عِبَادَكَ" to EnglishDhikr(
            "Protection on the Day of Resurrection",
            "O Allah, protect me from Your punishment on the day You raise Your servants."
        ),
        "بِاسْمِكَ رَبِّي وَضَعْتُ جَنْبِي وَبِكَ أَرْفَعُهُ، فَإِنْ أَمْسَكْتَ نَفْسِي فَارْحَمْهَا، وَإِنْ أَرْسَلْتَهَا فَاحْفَظْهَا بِمَا تَحْفَظُ بِهِ عِبَادَكَ الصَّالِحِينَ" to EnglishDhikr(
            "Entrusting the soul to Allah",
            "In Your name, my Lord, I lie down, and by Your will I rise. If You keep my soul, have mercy on it. If You return it, guard it as You guard Your righteous servants."
        ),
        "اللَّهُمَّ إِنِّي أَسْتَخِيرُكَ بِعِلْمِكَ وَأَسْتَقْدِرُكَ بِقُدْرَتِكَ، وَأَسْأَلُكَ مِنْ فَضْلِكَ الْعَظِيمِ، فَإِنَّكَ تَقْدِرُ وَلَا أَقْدِرُ، وَتَعْلَمُ وَلَا أَعْلَمُ، وَأَنْتَ عَلَّامُ الْغُيُوبِ. اللَّهُمَّ إِنْ كُنْتَ تَعْلَمُ أَنَّ هَذَا الْأَمْرَ خَيْرٌ لِي فِي دِينِي وَمَعَاشِي وَعَاقِبَةِ أَمْرِي فَاقْدُرْهُ لِي وَيَسِّرْهُ لِي ثُمَّ بَارِكْ لِي فِيهِ، وَإِنْ كُنْتَ تَعْلَمُ أَنَّ هَذَا الْأَمْرَ شَرٌّ لِي فِي دِينِي وَمَعَاشِي وَعاقِبَةِ أَمْرِي فَاصْرِفْهُ عَنِّي وَاصْرِفْنِي عَنْهُ، وَاقْدُرْ لِي الْخَيْرَ حَيْثُ كَانَ ثُمَّ أَرْضِنِي بِهِ." to EnglishDhikr(
            "Seeking guidance in a decision (Istikhara)",
            "O Allah, through Your knowledge I ask You to choose what is best for me. Through Your power I ask You to give me strength, and I ask You for Your immense bounty. You have power and I do not. You know and I do not. You know all that is hidden. O Allah, if You know that this matter is good for my faith, my livelihood and the outcome of my affairs, decree it for me, make it easy for me and bless it for me. If You know that this matter is bad for my faith, my livelihood and the outcome of my affairs, turn it away from me and turn me away from it. Decree what is good for me wherever it may be, then make me content with it."
        ),
        "اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ، وَعَافِهِ وَاعْفُ عَنْهُ، وَأَكْرِمْ نُزُلَهُ، وَوَسِّعْ مُدْخَلَهُ، وَاغْسِلْهُ بِالْمَاءِ وَالثَّلْجِ وَالْبَرَدِ، وَنَقِّهِ مِنَ الْخَطَايَا كَمَا نَقَّيْتَ الثَّوْبَ الْأَبْيَضَ مِنَ الدَّنَسِ، وَأَبْدِلْهُ دَارًا خَيْرًا مِنْ دَارِهِ، وَأَهْلًا خَيْرًا مِنْ أَهْلِهِ، وَزَوْجًا خَيْرًا مِنْ زَوْجِهِ، وَأَدْخِلْهُ الْجَنَّةَ، وَأَعِذْهُ مِنْ عَذَابِ الْقَبْرِ أَوْ مِنْ عَذَابِ النَّارِ" to EnglishDhikr(
            "Prayer for the deceased",
            "O Allah, forgive him and have mercy on him. Grant him well-being and pardon him. Honor his arrival and make his resting place spacious. Wash him with water, snow and hail. Cleanse him of sins as You cleanse a white garment of dirt. Give him a better home, a better family and a better spouse than those he had. Admit him to Paradise and protect him from the punishment of the grave or the punishment of the Fire."
        ),
        "اللَّهُمَّ اغْفِرْ لِحَيِّنَا وَمَيِّتِنَا، وَصَغِيرِنَا وَكَبِيرِنَا، وَذَكَرِنَا وَأُنْثَانَا، وَشَاهِدِنَا وَغَائِبِنَا، اللَّهُمَّ مَنْ أَحْيَيْتَهُ مِنَّا فَأَحْيِهِ عَلَى الْإِيمَانِ، وَمَنْ تَوَفَّيْتَهُ مِنَّا فَتَوَفَّهُ عَلَى الْإِسْلَامِ، اللَّهُمَّ لَا تَحْرِمْنَا أَجْرَهُ، وَلَا تُضِلَّنَا بَعْدَهُ" to EnglishDhikr(
            "Prayer for the living and the dead",
            "O Allah, forgive our living and our dead, our young and our old, our men and our women, those present and those absent. O Allah, let those of us You keep alive live in faith, and let those You take in death die in submission to You. O Allah, do not deprive us of the reward for him or let us go astray after him."
        ),
        "اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ لَكَ بِذَنْبِي، فَاغْفِرْ لِي، فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ" to EnglishDhikr(
            "The foremost prayer for forgiveness",
            "O Allah, You are my Lord. There is no god but You. You created me and I am Your servant. I keep my covenant and promise to You as best I can. I seek refuge in You from the evil I have done. I acknowledge Your blessings upon me and admit my sin. Forgive me, for no one forgives sins but You."
        ),
        "اللَّهُمَّ إِنِّي ظَلَمْتُ نَفْسِي ظُلْمًا كَثِيرًا، وَلَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ، فَاغْفِرْ لِي مَغْفِرَةً مِنْ عِنْدِكَ، وَارْحَمْنِي، إِنَّكَ أَنْتَ الْغَفُورُ الرَّحِيمُ" to EnglishDhikr(
            "Admitting one’s wrongs",
            "O Allah, I have greatly wronged myself, and no one forgives sins but You. Grant me forgiveness from You and have mercy on me. You are the All-Forgiving, the Most Merciful."
        ),
        "اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ، وَالْعَجْزِ وَالْكَسَلِ، وَالْجُبْنِ وَالْبُخْلِ، وَضَلَعِ الدَّيْنِ وَغَلَبَةِ الرِّجَالِ" to EnglishDhikr(
            "Relief from worry and debt",
            "O Allah, I seek refuge in You from worry and grief, helplessness and laziness, cowardice and stinginess, the burden of debt and being overpowered by others."
        ),
        "اللَّهُمَّ إِنِّي أَسْأَلُكَ الْهُدَى وَالتُّقَى وَالْعَفَافَ وَالْغِنَى" to EnglishDhikr(
            "Guidance and self-restraint",
            "O Allah, I ask You for guidance, mindfulness of You, chastity and self-sufficiency."
        ),
        "اللَّهُمَّ أَصْلِحْ لِي دِينِيَ الَّذِي هُوَ عِصْمَةُ أَمْرِي، وَأَصْلِحْ لِي دُنْيَايَ الَّتِي فِيهَا مَعَاشِي، وَأَصْلِحْ لِي آخِرَتِيَ الَّتِي فِيهَا مَعَادِي، وَاجْعَلِ الْحَيَاةَ زِيَادَةً لِي فِي كُلِّ خَيْرٍ، وَاجْعَلِ الْمَوْتَ رَاحَةً لِي مِنْ كُلِّ شَرٍّ" to EnglishDhikr(
            "Good in this life and the next",
            "O Allah, set right my faith, which safeguards my affairs. Set right my worldly life, where I earn my living, and my Hereafter, to which I will return. Make life an opportunity for me to increase in every good and make death a relief for me from every evil."
        ),
        "اللَّهُمَّ اغْفِرْ لِي، وَارْحَمْنِي، وَاهْدِنِي، وَعَافِنِي، وَارْزُقْنِي" to EnglishDhikr(
            "Mercy, guidance and provision",
            "O Allah, forgive me, have mercy on me, guide me, grant me well-being and provide for me."
        ),
        "اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ شَرِّ مَا عَمِلْتُ، وَمِنْ شَرِّ مَا لَمْ أَعْمَلْ" to EnglishDhikr(
            "Refuge from wrongdoing",
            "O Allah, I seek refuge in You from the evil of what I have done and of what I have not done."
        ),
        "اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ عِلْمٍ لَا يَنْفَعُ، وَمِنْ قَلْبٍ لَا يَخْشَعُ، وَمِنْ نَفْسٍ لَا تَشْبَعُ، وَمِنْ دَعْوَةٍ لَا يُسْتَجَابُ لَهَا" to EnglishDhikr(
            "A receptive heart",
            "O Allah, I seek refuge in You from knowledge that brings no benefit, a heart that feels no reverence, a soul that is never satisfied and a prayer that goes unanswered."
        ),
        "اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ زَوَالِ نِعْمَتِكَ، وَتَحَوُّلِ عَافِيَتِكَ، وَفُجَاءَةِ نِقْمَتِكَ، وَجَمِيعِ سَخَطِكَ" to EnglishDhikr(
            "Protection from sudden hardship",
            "O Allah, I seek refuge in You from losing Your blessings, a change in the well-being You have granted, Your sudden punishment and all that displeases You."
        ),
        "اللَّهُمَّ رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً، وَفِي الْآخِرَةِ حَسَنَةً، وَقِنَا عَذَابَ النَّارِ" to EnglishDhikr(
            "Good in both worlds",
            "O Allah, our Lord, grant us good in this world and good in the Hereafter, and protect us from the punishment of the Fire."
        ),
        "رَبَّنَا تَقَبَّلْ مِنَّا ۖ إِنَّكَ أَنتَ السَّمِيعُ الْعَلِيمُ" to EnglishDhikr(
            "Acceptance of good deeds",
            "Our Lord, accept this from us. You are the All-Hearing, the All-Knowing."
        ),
        "رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ" to EnglishDhikr(
            "Good in this world and the Hereafter",
            "Our Lord, grant us good in this world and good in the Hereafter, and protect us from the punishment of the Fire."
        ),
        "رَبَّنَا أَفْرِغْ عَلَيْنَا صَبْرًا وَثَبِّتْ أَقْدَامَنَا وَانصُرْنَا عَلَى الْقَوْمِ الْكَافِرِينَ" to EnglishDhikr(
            "Patience and steadfastness",
            "Our Lord, pour patience upon us, make our feet firm and grant us victory over the disbelieving people."
        ),
        "رَبَّنَا لَا تُؤَاخِذْنَا إِن نَّسِينَا أَوْ أَخْطَأْنَا ۚ رَبَّنَا وَلَا تَحْمِلْ عَلَيْنَا إِصْرًا كَمَا حَمَلْتَهُ عَلَى الَّذِينَ مِن قَبْلِنَا ۚ رَبَّنَا وَلَا تُحَمِّلْنَا مَا لَا طَاقَةَ لَنَا بِهِ ۖ وَاعْفُ عَنَّا وَاغْفِرْ لَنَا وَارْحَمْنَا ۚ أَنتَ مَوْلَانَا فَانصُرْنَا عَلَى الْقَوْمِ الْكَافِرِينَ" to EnglishDhikr(
            "Pardon and relief from burdens",
            "Our Lord, do not hold us accountable if we forget or make a mistake. Our Lord, do not lay on us a burden like the one You laid on those before us. Our Lord, do not burden us with more than we can bear. Pardon us, forgive us and have mercy on us. You are our Protector, so grant us victory over the disbelieving people."
        ),
        "رَبَّنَا لَا تُزِغْ قُلُوبَنَا بَعْدَ إِذْ هَدَيْتَنَا وَهَبْ لَنَا مِن لَّدُنكَ رَحْمَةً ۚ إِنَّكَ أَنتَ الْوَهَّابُ" to EnglishDhikr(
            "Steadfast hearts",
            "Our Lord, do not let our hearts stray after You have guided us. Grant us mercy from You. You are the Giver of all gifts."
        ),
        "رَبَّنَا إِنَّنَا آمَنَّا فَاغْفِرْ لَنَا ذُنُوبَنَا وَقِنَا عَذَابَ النَّارِ" to EnglishDhikr(
            "Forgiveness and protection from the Fire",
            "Our Lord, we have believed, so forgive our sins and protect us from the punishment of the Fire."
        ),
        "رَبَّنَا آمَنَّا بِمَا أَنزَلْتَ وَاتَّبَعْنَا الرَّسُولَ فَاكْتُبْنَا مَعَ الشَّاهِدِينَ" to EnglishDhikr(
            "Being among the witnesses",
            "Our Lord, we believe in what You have revealed and follow the Messenger, so count us among the witnesses."
        ),
        "رَبَّنَا اغْفِرْ لَنَا ذُنُوبَنَا وَإِسْرَافَنَا فِي أَمْرِنَا وَثَبِّتْ أَقْدَامَنَا وَانصُرْنَا عَلَى الْقَوْمِ الْكَافِرِينَ" to EnglishDhikr(
            "Forgiveness for our excesses",
            "Our Lord, forgive our sins and the excesses in our conduct. Make our feet firm and grant us victory over the disbelieving people."
        ),
        "رَبَّنَا ظَلَمْنَا أَنفُسَنَا وَإِن لَّمْ تَغْفِرْ لَنَا وَتَرْحَمْنَا لَنَكُونَنَّ مِنَ الْخَاسِرِينَ" to EnglishDhikr(
            "Repentance of Adam and his wife",
            "Our Lord, we have wronged ourselves. If You do not forgive us and have mercy on us, we will surely be among the losers."
        ),
        "رَبَّنَا أَفْرِغْ عَلَيْنَا صَبْرًا وَتَوَفَّنَا مُسْلِمِينَ" to EnglishDhikr(
            "Patience and submission",
            "Our Lord, pour patience upon us and let us die in submission to You."
        ),
        "رَبِّ اجْعَلْنِي مُقِيمَ الصَّلَاةِ وَمِن ذُرِّيَّتِي ۚ رَبَّنَا وَتَقَبَّلْ دُعَاءِ" to EnglishDhikr(
            "Steadfastness in prayer",
            "My Lord, make me and my descendants steadfast in prayer. Our Lord, accept my supplication."
        ),
        "رَبَّنَا اغْفِرْ لِي وَلِوَالِدَيَّ وَلِلْمُؤْمِنِينَ يَوْمَ يَقُومُ الْحِسَابُ" to EnglishDhikr(
            "Forgiveness for parents and believers",
            "Our Lord, forgive me, my parents and the believers on the Day of Reckoning."
        ),
        "رَبِّ اشْرَحْ لِي صَدْرِي ۝ وَيَسِّرْ لِي أَمْرِي" to EnglishDhikr(
            "An open heart and ease",
            "My Lord, open my heart and make my task easy for me."
        ),
        "رَبِّ زِدْنِي عِلْمًا" to EnglishDhikr(
            "Growth in knowledge",
            "My Lord, increase me in knowledge."
        ),
        "رَبَّنَا هَبْ لَنَا مِنْ أَزْوَاجِنَا وَذُرِّيَّاتِنَا قُرَّةَ أَعْيُنٍ وَاجْعَلْنَا لِلْمُتَّقِينَ إِمَامًا" to EnglishDhikr(
            "Joy in family life",
            "Our Lord, give us joy in our spouses and children, and make us examples for those who are mindful of You."
        ),
        "رَبَّنَا اغْفِرْ لَنَا وَلِإِخْوَانِنَا الَّذِينَ سَبَقُونَا بِالْإِيمَانِ وَلَا تَجْعَلْ فِي قُلُوبِنَا غِلًّا لِّلَّذِينَ آمَنُوا رَبَّنَا إِنَّكَ رَءُوفٌ رَّحِيمٌ" to EnglishDhikr(
            "Freedom from resentment",
            "Our Lord, forgive us and our brothers and sisters who preceded us in faith. Leave no resentment in our hearts toward those who believe. Our Lord, You are full of kindness and mercy."
        ),
        "اهْدِنَا الصِّرَاطَ الْمُسْتَقِيمَ ۝ صِرَاطَ الَّذِينَ أَنْعَمْتَ عَلَيْهِمْ غَيْرِ الْمَغْضُوبِ عَلَيْهِمْ وَلَا الضَّالِّينَ" to EnglishDhikr(
            "Guidance to the straight path",
            "Guide us along the straight path, the path of those You have blessed, not those who have incurred Your anger or those who have gone astray."
        ),
        "رَبِّ هَبْ لِي مِن لَّدُنكَ ذُرِّيَّةً طَيِّبَةً ۖ إِنَّكَ سَمِيعُ الدُّعَاءِ" to EnglishDhikr(
            "Righteous offspring",
            "My Lord, grant me good offspring from You. You hear every prayer."
        ),
        "حَسْبُنَا اللَّهُ وَنِعْمَ الْوَكِيلُ" to EnglishDhikr(
            "Allah is sufficient for us",
            "Allah is enough for us, and He is the best Guardian."
        ),
        "رَبَّنَا مَا خَلَقْتَ هَٰذَا بَاطِلًا سُبْحَانَكَ فَقِنَا عَذَابَ النَّارِ" to EnglishDhikr(
            "Reflecting on creation",
            "Our Lord, You did not create all this without purpose. Glory be to You! Protect us from the punishment of the Fire."
        ),
        "رَّبَّنَا إِنَّنَا سَمِعْنَا مُنَادِيًا يُنَادِي لِلْإِيمَانِ أَنْ آمِنُوا بِرَبِّكُمْ فَآمَنَّا ۚ رَبَّنَا فَاغْفِرْ لَنَا ذُنُوبَنَا وَكَفِّرْ عَنَّا سَيِّئَاتِنَا وَتَوَفَّنَا مَعَ الْأَبْرَارِ" to EnglishDhikr(
            "Answering the call to faith",
            "Our Lord, we heard a caller inviting us to faith, saying, “Believe in your Lord,” and we believed. Our Lord, forgive our sins, erase our misdeeds and let us die among the righteous."
        ),
        "رَبَّنَا وَآتِنَا مَا وَعَدتَّنَا عَلَىٰ رُسُلِكَ وَلَا تُخْزِنَا يَوْمَ الْقِيَامَةِ ۖ إِنَّكَ لَا تُخْلِفُ الْمِيعَادَ" to EnglishDhikr(
            "Hope in Allah’s promise",
            "Our Lord, grant us what You promised us through Your messengers and do not disgrace us on the Day of Resurrection. You never break Your promise."
        ),
        "وَاجْعَل لَّنَا مِن لَّدُنكَ وَلِيًّا وَاجْعَل لَّنَا مِن لَّدُنكَ نَصِيرًا" to EnglishDhikr(
            "A protector and a helper",
            "Grant us a protector from You and grant us a helper from You."
        ),
        "وَارْزُقْنَا وَأَنتَ خَيْرُ الرَّازِقِينَ" to EnglishDhikr(
            "Asking for provision",
            "Provide for us, for You are the best of providers."
        ),
        "رَبَّنَا افْتَحْ بَيْنَنَا وَبَيْنَ قَوْمِنَا بِالْحَقِّ وَأَنتَ خَيْرُ الْفَاتِحِينَ" to EnglishDhikr(
            "A just decision",
            "Our Lord, judge between us and our people in truth. You are the best of judges."
        ),
        "وَأَدْخِلْنَا فِي رَحْمَتِكَ ۖ وَأَنتَ أَرْحَمُ الرَّاحِمِينَ" to EnglishDhikr(
            "Embraced by mercy",
            "Admit us into Your mercy. You are the most merciful of all who show mercy."
        ),
        "أَنتَ وَلِيُّنَا فَاغْفِرْ لَنَا وَارْحَمْنَا ۖ وَأَنتَ خَيْرُ الْغَافِرِينَ" to EnglishDhikr(
            "Forgiveness from our Protector",
            "You are our Protector. Forgive us and have mercy on us. You are the best of those who forgive."
        ),
        "رَبَّنَا لَا تَجْعَلْنَا فِتْنَةً لِّلْقَوْمِ الظَّالِمِينَ ۝ وَنَجِّنَا بِرَحْمَتِكَ مِنَ الْقَوْمِ الْكَافِرِينَ" to EnglishDhikr(
            "Deliverance from oppression",
            "Our Lord, do not make us a trial for the wrongdoing people. By Your mercy, rescue us from the disbelieving people."
        ),
        "فَاطِرَ السَّمَاوَاتِ وَالْأَرْضِ أَنتَ وَلِيِّي فِي الدُّنْيَا وَالْآخِرَةِ ۖ تَوَفَّنِي مُسْلِمًا وَأَلْحِقْنِي بِالصَّالِحِينَ" to EnglishDhikr(
            "Joining the righteous",
            "Originator of the heavens and the earth, You are my Protector in this world and the Hereafter. Let me die in submission to You and join me with the righteous."
        ),
        "رَّبِّ ارْحَمْهُمَا كَمَا رَبَّيَانِي صَغِيرًا" to EnglishDhikr(
            "Mercy for parents",
            "My Lord, have mercy on them both, as they raised me when I was small."
        ),
        "رَّبِّ أَدْخِلْنِي مُدْخَلَ صِدْقٍ وَأَخْرِجْنِي مُخْرَجَ صِدْقٍ وَاجْعَل لِّي مِن لَّدُنكَ سُلْطَانًا نَّصِيرًا" to EnglishDhikr(
            "Entering and leaving with integrity",
            "My Lord, let me enter with integrity and leave with integrity. Grant me supporting authority from You."
        ),
        "رَبَّنَا آتِنَا مِن لَّدُنكَ رَحْمَةً وَهَيِّئْ لَنَا مِنْ أَمْرِنَا رَشَدًا" to EnglishDhikr(
            "Mercy and sound judgment",
            "Our Lord, grant us mercy from You and guide us to what is right in our situation."
        ),
        "لَّا إِلَٰهَ إِلَّا أَنتَ سُبْحَانَكَ إِنِّي كُنتُ مِنَ الظَّالِمِينَ" to EnglishDhikr(
            "The prayer of Yunus",
            "There is no god but You. Glory be to You! I have truly been among the wrongdoers."
        ),
        "رَبِّ لَا تَذَرْنِي فَرْدًا وَأَنتَ خَيْرُ الْوَارِثِينَ" to EnglishDhikr(
            "The prayer of Zakariyya",
            "My Lord, do not leave me without an heir, though You are the best of inheritors."
        ),
        "رَّبِّ أَنزِلْنِي مُنزَلًا مُّبَارَكًا وَأَنتَ خَيْرُ الْمُنزِلِينَ" to EnglishDhikr(
            "A blessed landing",
            "My Lord, let me land in a blessed place. You are the best to bring people safely to land."
        ),
        "رَّبِّ أَعُوذُ بِكَ مِنْ هَمَزَاتِ الشَّيَاطِينِ ۝ وَأَعُوذُ بِكَ رَبِّ أَن يَحْضُرُونِ" to EnglishDhikr(
            "Protection from the devils",
            "My Lord, I seek refuge in You from the promptings of the devils. My Lord, I seek refuge in You from their presence."
        ),
        "رَبَّنَا آمَنَّا فَاغْفِرْ لَنَا وَارْحَمْنَا وَأَنتَ خَيْرُ الرَّاحِمِينَ" to EnglishDhikr(
            "Faith and mercy",
            "Our Lord, we believe. Forgive us and have mercy on us. You are the best of those who show mercy."
        ),
        "رَّبِّ اغْفِرْ وَارْحَمْ وَأَنتَ خَيْرُ الرَّاحِمِينَ" to EnglishDhikr(
            "Forgiveness and mercy",
            "My Lord, forgive and have mercy. You are the best of those who show mercy."
        ),
        "رَبَّنَا اصْرِفْ عَنَّا عَذَابَ جَهَنَّمَ ۖ إِنَّ عَذَابَهَا كَانَ غَرَامًا ۝ إِنَّهَا سَاءَتْ مُسْتَقَرًّا وَمُقَامًا" to EnglishDhikr(
            "Protection from Hell",
            "Our Lord, turn the punishment of Hell away from us. Its punishment is relentless. What a terrible place to settle and stay!"
        ),
        "وَاجْعَل لِّي لِسَانَ صِدْقٍ فِي الْآخِرِينَ ۝ وَاجْعَلْنِي مِن وَرَثَةِ جَنَّةِ النَّعِيمِ" to EnglishDhikr(
            "A lasting good name",
            "Grant me a good name among later generations and make me one of those who inherit the Garden of Bliss."
        ),
        "وَلَا تُخْزِنِي يَوْمَ يُبْعَثُونَ ۝ يَوْمَ لَا يَنفَعُ مَالٌ وَلَا بَنُونَ ۝ إِلَّا مَنْ أَتَى اللَّهَ بِقَلْبٍ سَلِيمٍ" to EnglishDhikr(
            "A sound heart",
            "Do not disgrace me on the day they are raised, the day when neither wealth nor children will help anyone except those who come to Allah with a sound heart."
        ),
        "رَبِّ إِنِّي ظَلَمْتُ نَفْسِي فَاغْفِرْ لِي" to EnglishDhikr(
            "The repentance of Musa",
            "My Lord, I have wronged myself, so forgive me."
        ),
        "رَبِّ نَجِّنِي مِنَ الْقَوْمِ الظَّالِمِينَ" to EnglishDhikr(
            "Safety from wrongdoers",
            "My Lord, rescue me from the wrongdoing people."
        ),
        "رَبِّ إِنِّي لِمَا أَنزَلْتَ إِلَيَّ مِنْ خَيْرٍ فَقِيرٌ" to EnglishDhikr(
            "In need of Allah’s goodness",
            "My Lord, I am in need of whatever good You send down to me."
        ),
        "رَبِّ انصُرْنِي عَلَى الْقَوْمِ الْمُفْسِدِينَ" to EnglishDhikr(
            "Help against corruption",
            "My Lord, help me against the people who spread corruption."
        ),
        "رَبِّ هَبْ لِي مِنَ الصَّالِحِينَ" to EnglishDhikr(
            "A righteous child",
            "My Lord, grant me a righteous child."
        ),
        "رَبَّنَا وَسِعْتَ كُلَّ شَيْءٍ رَّحْمَةً وَعِلْمًا فَاغْفِرْ لِلَّذِينَ تَابُوا وَاتَّبَعُوا سَبِيلَكَ وَقِهِمْ عَذَابَ الْجَحِيمِ" to EnglishDhikr(
            "Forgiveness for those who repent",
            "Our Lord, Your mercy and knowledge encompass everything. Forgive those who repent and follow Your way, and protect them from the punishment of the Blaze."
        ),
        "رَبَّنَا وَأَدْخِلْهُمْ جَنَّاتِ عَدْنٍ الَّتِي وَعَدتَّهُمْ وَمَن صَلَحَ مِنْ آبَائِهِمْ وَأَزْوَاجِهِمْ وَذُرِّيَّاتِهِمْ ۚ إِنَّكَ أَنتَ الْعَزِيزُ الْحَكِيمُ ۝ وَقِهِمُ السَّيِّئَاتِ ۚ وَمَن تَقِ السَّيِّئَاتِ يَوْمَئِذٍ فَقَدْ رَحِمْتَهُ ۚ وَذَٰلِكَ هُوَ الْفَوْزُ الْعَظِيمُ" to EnglishDhikr(
            "Reunion in Paradise",
            "Our Lord, admit them into the Gardens of Eternity You promised them, along with the righteous among their parents, spouses and descendants. You are the Almighty, the All-Wise. Protect them from the consequences of evil deeds. Whoever You protect from those consequences that Day has received Your mercy. That is the great triumph."
        ),
        "رَبِّ أَوْزِعْنِي أَنْ أَشْكُرَ نِعْمَتَكَ الَّتِي أَنْعَمْتَ عَلَيَّ وَعَلَىٰ وَالِدَيَّ وَأَنْ أَعْمَلَ صَالِحًا تَرْضَاهُ وَأَصْلِحْ لِي فِي ذُرِّيَّتِي ۖ إِنِّي تُبْتُ إِلَيْكَ وَإِنِّي مِنَ الْمُسْلِمِينَ" to EnglishDhikr(
            "Gratitude and righteous descendants",
            "My Lord, inspire me to be grateful for the blessings You have given me and my parents, and to do good that pleases You. Make my descendants righteous. I turn to You in repentance and I am among those who submit to You."
        ),
        "رَّبَّنَا عَلَيْكَ تَوَكَّلْنَا وَإِلَيْكَ أَنَبْنَا وَإِلَيْكَ الْمَصِيرُ" to EnglishDhikr(
            "Trust and repentance",
            "Our Lord, we put our trust in You, turn to You in repentance and will return to You."
        ),
        "رَبَّنَا لَا تَجْعَلْنَا فِتْنَةً لِّلَّذِينَ كَفَرُوا وَاغْفِرْ لَنَا رَبَّنَا ۖ إِنَّكَ أَنتَ الْعَزِيزُ الْحَكِيمُ" to EnglishDhikr(
            "Protection from becoming a trial",
            "Our Lord, do not make us a trial for those who disbelieve. Forgive us, our Lord. You are the Almighty, the All-Wise."
        ),
        "رَبَّنَا أَتْمِمْ لَنَا نُورَنَا وَاغْفِرْ لَنَا ۖ إِنَّكَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ" to EnglishDhikr(
            "Completing our light",
            "Our Lord, perfect our light for us and forgive us. You have power over everything."
        ),
        "رَبِّ ابْنِ لِي عِندَكَ بَيْتًا فِي الْجَنَّةِ" to EnglishDhikr(
            "A home in Paradise",
            "My Lord, build me a home near You in Paradise."
        ),
        "رَّبِّ اغْفِرْ لِي وَلِوَالِدَيَّ وَلِمَن دَخَلَ بَيْتِيَ مُؤْمِنًا وَلِلْمُؤْمِنِينَ وَالْمُؤْمِنَاتِ" to EnglishDhikr(
            "Forgiveness for all believers",
            "My Lord, forgive me, my parents, everyone who enters my home as a believer, and all believing men and women."
        ),
    )

    private val published = mapOf(
        1 to ("اللَّهُمَّ صَيِّبًا نَافِعًا" to EnglishDhikr(
            "When it rains",
            "O Allah, send beneficial rain."
        )),
        2 to ("مُطِرْنَا بِفَضْلِ اللَّهِ وَرَحْمَتِهِ" to EnglishDhikr(
            "After the rain",
            "We have received rain by Allah’s grace and mercy."
        )),
        3 to ("اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَهَا وَخَيْرَ مَا فِيهَا وَخَيْرَ مَا أُرْسِلَتْ بِهِ، وَأَعُوذُ بِكَ مِنْ شَرِّهَا وَشَرِّ مَا فِيهَا وَشَرِّ مَا أُرْسِلَتْ بِهِ" to EnglishDhikr(
            "When the wind blows",
            "O Allah, I ask You for its good, the good it carries and the good for which it was sent. I seek refuge in You from its evil, the evil it carries and the evil for which it was sent."
        )),
        4 to ("الْحَمْدُ لِلَّهِ" to EnglishDhikr(
            "After sneezing",
            "All praise belongs to Allah."
        )),
        5 to ("يَرْحَمُكَ اللَّهُ" to EnglishDhikr(
            "Responding to a sneeze",
            "May Allah have mercy on you."
        )),
        6 to ("يَهْدِيكُمُ اللَّهُ وَيُصْلِحُ بَالَكُمْ" to EnglishDhikr(
            "Replying to a blessing after sneezing",
            "May Allah guide you and set your affairs right."
        )),
        7 to ("لَا بَأْسَ، طَهُورٌ إِنْ شَاءَ اللَّهُ" to EnglishDhikr(
            "Visiting someone who is ill",
            "Do not worry. May this be a purification, if Allah wills."
        )),
        8 to ("اللَّهُمَّ رَبَّ النَّاسِ أَذْهِبِ الْبَاسَ، اشْفِهِ وَأَنْتَ الشَّافِي، لَا شِفَاءَ إِلَّا شِفَاؤُكَ، شِفَاءً لَا يُغَادِرُ سَقَمًا" to EnglishDhikr(
            "A prayer for healing",
            "O Allah, Lord of humankind, remove the suffering and heal him. You are the Healer. There is no healing except Your healing. Grant a cure that leaves no illness behind."
        )),
    )
}

internal val englishDhikrSources = mapOf(
    "هرکس هنگام صبح آن را بخواند تا شب از گزند جنیان در امان خدا خواهد بود (صحیح الترغیب)." to "Recite in the morning for protection from the jinn until evening (Sahih at-Targhib).",
    "سه مرتبه خواندن آن در صبح و شام، انسان را از هر بدی کفایت می‌کند (سنن الترمذی و ابوداود)." to "Recite three times morning and evening for protection from all harm (At-Tirmidhi and Abu Dawud).",
    "سید الاستغفار - هرکس در روز با یقین بگوید و پیش از شب بمیرد، اهل بهشت است (صحیح البخاری)." to "Whoever says this with conviction during the day and dies before nightfall will enter Paradise (Sahih al-Bukhari).",
    "سه بار در صبح؛ هیچ بلای ناگهانی تا شب به او زیانی نمی‌رساند (سنن ابوداود و الترمذی)." to "Recite three times in the morning for protection from sudden harm until evening (Abu Dawud and At-Tirmidhi).",
    "هرکس سه بار در صبح بگوید، بر خداست که در روز قیامت او را خشنود سازد (سنن ابوداود و الترمذی)." to "Allah promises to please whoever says this three times in the morning on the Day of Resurrection (Abu Dawud and At-Tirmidhi).",
    "چهار بار در صبح؛ سبب رهایی از آتش می‌شود (سنن ابوداود، الأدب المفرد و عمل الیوم واللیلة)." to "Recite four times in the morning for deliverance from the Fire (Abu Dawud, Al-Adab al-Mufrad and Amal al-Yawm wa al-Laylah).",
    "هرکس آن را در صبح بگوید، شکر آن روز را به‌جا آورده است (سنن ابوداود و عمل الیوم واللیلة)." to "Whoever says this in the morning has given thanks for that day (Abu Dawud and Amal al-Yawm wa al-Laylah).",
    "سه بار در صبح و شام (سنن ابوداود، مسند احمد و عمل الیوم واللیلة)." to "Three times morning and evening (Abu Dawud, Musnad Ahmad and Amal al-Yawm wa al-Laylah).",
    "پیامبر (ص) این دعا را در صبح و شام ترک نمی‌کرد (سنن ابوداود و ابن ماجه)." to "The Prophet never omitted this prayer in the morning or evening (Abu Dawud and Ibn Majah).",
    "برای صبح، شام و هنگام خواب (سنن الترمذی و ابوداود)." to "In the morning, in the evening and at bedtime (At-Tirmidhi and Abu Dawud).",
    "دعای آغاز روز (سنن ابوداود)." to "At the start of the day (Abu Dawud).",
    "از اذکار صبح و شام (مسند احمد و عمل الیوم واللیلة)." to "Morning and evening (Musnad Ahmad and Amal al-Yawm wa al-Laylah).",
    "صد بار در صبح و شام؛ کسی جز آن‌که همانند یا بیشتر بگوید، عملی برتر نمی‌آورد (صحیح مسلم و سنن الترمذی)." to "One hundred times morning and evening. Only someone who says as much or more can match or surpass this deed (Muslim and At-Tirmidhi).",
    "ده بار در صبح و شام؛ سبب پاداش، آمرزش و حفاظت از شیطان است (مسند احمد، سنن ابوداود و عمل الیوم واللیلة)." to "Ten times morning and evening for reward, forgiveness and protection from Satan (Musnad Ahmad, Abu Dawud and Amal al-Yawm wa al-Laylah).",
    "سه بار در صبح (صحیح مسلم)." to "Three times in the morning (Sahih Muslim).",
    "در صبح گفته می‌شود (سنن ابن ماجه)." to "In the morning (Ibn Majah).",
    "ده بار در صبح و شام (المعجم الکبیر طبرانی و مجمع الزوائد)." to "Ten times morning and evening (At-Tabarani’s Al-Mu‘jam al-Kabir and Majma‘ az-Zawa’id).",
    "صد بار در روز (حصن المسلم، ذکر ۹۶؛ صحیح بخاری ۶۳۰۷ و صحیح مسلم ۲۷۰۲)." to "One hundred times a day (Hisn al-Muslim 96, Sahih al-Bukhari 6307 and Sahih Muslim 2702).",
    "هفت بار صبح و شام؛ روایت موقوف از ابوالدرداء در سنن ابی‌داود ۵۰۸۱، با اختلاف در درجهٔ اعتبار. عبارت از سورهٔ توبه، آیهٔ ۱۲۹ است." to "Seven times morning and evening. Reported from Abu ad-Darda in Abu Dawud 5081. Its grading is disputed. The words are from Quran 9:129.",
    "هرکس هنگام شب آن را بخواند تا صبح از گزند جنیان در امان خدا خواهد بود (صحیح الترغیب)." to "Recite at night for protection from the jinn until morning (Sahih at-Targhib).",
    "سه مرتبه خواندن آن در شامگاه، انسان را از هر بدی کفایت می‌کند (سنن الترمذی و ابوداود)." to "Recite three times in the evening for protection from all harm (At-Tirmidhi and Abu Dawud).",
    "سید الاستغفار - هر کس شب‌هنگام با یقین بخواند و پیش از صبح وفات کند، اهل بهشت است (صحیح البخاری)." to "Whoever says this with conviction at night and dies before morning will enter Paradise (Sahih al-Bukhari).",
    "سه بار در آغاز شب؛ هیچ بلای ناگهانی تا صبح به او زیانی نمی‌رساند (سنن ابوداود و الترمذی)." to "Recite three times at nightfall for protection from sudden harm until morning (Abu Dawud and At-Tirmidhi).",
    "سه بار در شب؛ هیچ زهر و گزندی در آن شب به او زیان نمی‌رساند (صحیح مسلم)." to "Three times at night for protection from poison and harm that night (Sahih Muslim).",
    "چهار بار در شام؛ سبب رهایی از آتش می‌شود (سنن ابوداود، الأدب المفرد و عمل الیوم واللیلة)." to "Recite four times in the evening for deliverance from the Fire (Abu Dawud, Al-Adab al-Mufrad and Amal al-Yawm wa al-Laylah).",
    "هرکس آن را در شام بگوید، شکر آن شب را به‌جا آورده است (سنن ابوداود و عمل الیوم واللیلة)." to "Whoever says this in the evening has given thanks for that night (Abu Dawud and Amal al-Yawm wa al-Laylah).",
    "سه بار در صبح و شام (مسند احمد، سنن الترمذی و عمل الیوم واللیلة)." to "Three times morning and evening (Musnad Ahmad, At-Tirmidhi and Amal al-Yawm wa al-Laylah).",
    "از اذکار صحیح صبح و شام (المستدرک حاکم و صحیح الترغیب)." to "Morning and evening (Al-Hakim’s Al-Mustadrak and Sahih at-Targhib).",
    "دعای آغاز شب (سنن ابوداود)." to "At the start of the night (Abu Dawud).",
    "رسول خدا (ص) فرمودند: همانا من در هر روز صد بار از خداوند طلب آمرزش می‌کنم (صحیح مسلم)." to "The Prophet said that he sought Allah’s forgiveness one hundred times every day (Sahih Muslim).",
    "هرکس صد بار در روز بگوید، گناهانش بخشیده می‌شود حتی اگر به اندازه کف دریا باشد (صحیح البخاری و مسلم)." to "Whoever says this one hundred times a day is forgiven even if their sins are as abundant as sea foam (Al-Bukhari and Muslim).",
    "خواندن ۱۰ بار آن، ثوابی معادل آزاد کردن چهار بنده از فرزندان اسماعیل دارد (صحیح البخاری و مسلم)." to "Saying this ten times carries the reward of freeing four descendants of Ishmael from slavery (Al-Bukhari and Muslim).",
    "گنجی از گنج‌های بهشت است (صحیح البخاری و مسلم)." to "A treasure of Paradise (Al-Bukhari and Muslim).",
    "محبوب‌ترین سخنان نزد خداوند که موازین حسنات را سنگین می‌کند (صحیح مسلم)." to "Words beloved to Allah that weigh heavily on the scales of good deeds (Sahih Muslim).",
    "دعایی که پیامبر به علی آموختند؛ ترمذی ۳۵۶۳، حسن غریب. در ماجرای بدهی نقل شده؛ تعداد مخصوصی برای تکرارش تعیین نشده است." to "The Prophet taught this prayer to Ali in connection with debt. No specific repetition count is given (At-Tirmidhi 3563, hasan gharib).",
    "دعای پیامبر اکرم (ص) در هنگام افطار (سنن ابوداود)." to "The Prophet’s prayer when breaking the fast (Abu Dawud).",
    "دعای ویژه شب‌های قدر که پیامبر (ص) به حضرت عایشه (رض) آموزش دادند (سنن الترمذی)." to "The Prophet taught Aisha this prayer for the Night of Decree (At-Tirmidhi).",
    "صحیح بخاری، حدیث ۶۳۱۲؛ صحیح مسلم، حدیث ۲۷۱۱" to "Sahih al-Bukhari 6312 and Sahih Muslim 2711",
    "هنگام ورود؛ صحیح بخاری، حدیث ۱۴۲؛ صحیح مسلم، حدیث ۳۷۵" to "Upon entering (Sahih al-Bukhari 142 and Sahih Muslim 375).",
    "هنگام خروج؛ سنن ابوداوود، حدیث ۳۰؛ سنن ترمذی، حدیث ۷" to "Upon leaving (Abu Dawud 30 and At-Tirmidhi 7).",
    "هنگام پوشیدن لباس؛ سنن ابوداوود، حدیث ۴۰۲۳؛ سنن ترمذی، حدیث ۳۴۵۸" to "When getting dressed (Abu Dawud 4023 and At-Tirmidhi 3458).",
    "هنگام پوشیدن لباس نو؛ سنن ابوداوود، حدیث ۴۰۲۰؛ سنن ترمذی، حدیث ۱۷۶۷" to "When putting on new clothes (Abu Dawud 4020 and At-Tirmidhi 1767).",
    "پیش از غذا؛ سنن ابوداوود، حدیث ۳۷۶۷؛ سنن ترمذی، حدیث ۱۸۵۸" to "Before eating (Abu Dawud 3767 and At-Tirmidhi 1858).",
    "اگر گفتن نام خدا در آغاز غذا فراموش شد؛ سنن ابوداوود، حدیث ۳۷۶۷" to "If you forgot to mention Allah’s name at the beginning of the meal (Abu Dawud 3767).",
    "سنن ابوداوود، حدیث ۴۰۲۳؛ سنن ترمذی، حدیث ۳۴۵۸" to "Abu Dawud 4023 and At-Tirmidhi 3458",
    "سنن ابوداوود، حدیث ۵۰۹۵؛ سنن ترمذی، حدیث ۳۴۲۶" to "Abu Dawud 5095 and At-Tirmidhi 3426",
    "سنن ابوداوود، حدیث ۵۰۹۶" to "Abu Dawud 5096",
    "صحیح مسلم، حدیث ۷۱۳" to "Sahih Muslim 713",
    "پاسخ به مؤذن: هر جمله را همراه او تکرار کنید و هنگام «حَيَّ عَلَى الصَّلَاةِ» و «حَيَّ عَلَى الْفَلَاحِ» این را بگویید؛ صحیح مسلم، حدیث ۳۸۵" to "Repeat the words of the caller to prayer, but say this when he calls people to prayer and to success (Sahih Muslim 385).",
    "هنگام شنیدن شهادتین مؤذن؛ گناه گوینده آمرزیده می‌شود؛ صحیح مسلم، حدیث ۳۸۶" to "Say this when the caller recites the testimony of faith for forgiveness of sins (Sahih Muslim 386).",
    "پس از پایان اذان؛ شفاعت پیامبر ﷺ در روز قیامت برای گوینده واجب می‌شود؛ صحیح بخاری، حدیث ۶۱۴" to "Say this after the adhan for the Prophet’s intercession on the Day of Resurrection (Sahih al-Bukhari 614).",
    "سه بار پس از سلام نماز؛ صحیح مسلم، حدیث ۵۹۱" to "Three times after the closing greeting of prayer (Sahih Muslim 591).",
    "صحیح مسلم، حدیث ۵۹۱" to "Sahih Muslim 591",
    "سی‌وسه بار پس از هر نماز؛ صحیح مسلم، حدیث ۵۹۵؛ صحیح بخاری، حدیث ۸۴۳" to "Thirty-three times after each prayer (Sahih Muslim 595 and Sahih al-Bukhari 843).",
    "تکمیل صد؛ صحیح مسلم، حدیث ۵۹۷" to "To complete one hundred (Sahih Muslim 597).",
    "سوره زخرف، آیات ۱۳ و ۱۴؛ سنن ابوداوود، حدیث ۲۶۰۲" to "Quran 43:13–14 and Abu Dawud 2602",
    "صحیح مسلم، حدیث ۱۳۴۲" to "Sahih Muslim 1342",
    "هنگام بازگشت از سفر؛ صحیح مسلم، حدیث ۱۳۴۲" to "When returning from a journey (Sahih Muslim 1342).",
    "هنگام غلت‌زدن و بی‌قراری در شب؛ حصن المسلم، ذکر ۱۱۲" to "When tossing and turning at night (Hisn al-Muslim 112).",
    "هر کس قبل از خواب بخواند، نگهبانی از سوی خدا بر او می‌گمارد و شیطان تا صبح نزدیک او نمی‌شود (صحیح البخاری)." to "Whoever recites this before sleep will have a guardian from Allah, and Satan will stay away until morning (Sahih al-Bukhari).",
    "دعای پیامبر اکرم (ص) هنگام رفتن به بستر خواب (صحیح البخاری)." to "The Prophet’s prayer at bedtime (Sahih al-Bukhari).",
    "پیامبر (ص) هنگام خواب دست راست را زیر گونه می‌نهاد و این دعا را سه بار می‌خواند (سنن ابوداود و الترمذی)." to "At bedtime the Prophet placed his right hand under his cheek and said this three times (Abu Dawud and At-Tirmidhi).",
    "دعای نبوی هنگام خوابیدن برای سپردن روح به خداوند (صحیح البخاری و مسلم)." to "The Prophet’s bedtime prayer entrusting the soul to Allah (Al-Bukhari and Muslim).",
    "تسبیح پیش از خواب (صحیح البخاری)." to "Glorifying Allah before sleep (Sahih al-Bukhari).",
    "تحمید پیش از خواب (صحیح البخاری)." to "Praising Allah before sleep (Sahih al-Bukhari).",
    "تکبیر پیش از خواب (صحیح البخاری)." to "Declaring Allah’s greatness before sleep (Sahih al-Bukhari).",
    "پیامبر (ص) استخاره را همانند سوره‌ای از قرآن به اصحاب آموزش می‌دادند (صحیح البخاری)." to "The Prophet taught his companions Istikhara as he taught them a surah of the Quran (Sahih al-Bukhari).",
    "دعای پیامبر ﷺ در نماز جنازه؛ صحیح مسلم، حدیث ۹۶۳" to "The Prophet’s funeral prayer (Sahih Muslim 963).",
    "دعای پیامبر ﷺ در نماز جنازه؛ سنن ابوداوود، حدیث ۳۲۰۱؛ سنن ترمذی، حدیث ۱۰۲۴" to "The Prophet’s funeral prayer (Abu Dawud 3201 and At-Tirmidhi 1024).",
    "صحیح بخاری، حدیث ۶۳۰۶" to "Sahih al-Bukhari 6306",
    "صحیح بخاری، حدیث ۸۳۴" to "Sahih al-Bukhari 834",
    "صحیح بخاری، حدیث ۶۳۶۹" to "Sahih al-Bukhari 6369",
    "صحیح مسلم، حدیث ۲۷۲۱" to "Sahih Muslim 2721",
    "صحیح مسلم، حدیث ۲۷۲۰" to "Sahih Muslim 2720",
    "صحیح مسلم، حدیث ۲۶۹۷" to "Sahih Muslim 2697",
    "صحیح مسلم، حدیث ۲۷۱۶" to "Sahih Muslim 2716",
    "صحیح مسلم، حدیث ۲۷۲۲" to "Sahih Muslim 2722",
    "صحیح مسلم، حدیث ۲۷۳۹" to "Sahih Muslim 2739",
    "صحیح بخاری، حدیث ۶۳۸۹" to "Sahih al-Bukhari 6389",
    "سوره بقره، آیه ۱۲۷" to "Quran 2:127",
    "سوره بقره، آیه ۲۰۱" to "Quran 2:201",
    "سوره بقره، آیه ۲۵۰" to "Quran 2:250",
    "سوره بقره، آیه ۲۸۶" to "Quran 2:286",
    "سوره آل‌عمران، آیه ۸" to "Quran 3:8",
    "سوره آل‌عمران، آیه ۱۶" to "Quran 3:16",
    "سوره آل‌عمران، آیه ۵۳" to "Quran 3:53",
    "سوره آل‌عمران، آیه ۱۴۷" to "Quran 3:147",
    "سوره اعراف، آیه ۲۳" to "Quran 7:23",
    "سوره اعراف، آیه ۱۲۶" to "Quran 7:126",
    "سوره ابراهیم، آیه ۴۰" to "Quran 14:40",
    "سوره ابراهیم، آیه ۴۱" to "Quran 14:41",
    "سوره طه، آیات ۲۵ و ۲۶" to "Quran 20:25–26",
    "سوره طه، آیه ۱۱۴" to "Quran 20:114",
    "سوره فرقان، آیه ۷۴" to "Quran 25:74",
    "سوره حشر، آیه ۱۰" to "Quran 59:10",
    "سوره فاتحه، آیات ۶ و ۷" to "Quran 1:6–7",
    "سوره آل‌عمران، آیه ۳۸" to "Quran 3:38",
    "سوره آل‌عمران، آیه ۱۷۳" to "Quran 3:173",
    "سوره آل‌عمران، آیه ۱۹۱" to "Quran 3:191",
    "سوره آل‌عمران، آیه ۱۹۳" to "Quran 3:193",
    "سوره آل‌عمران، آیه ۱۹۴" to "Quran 3:194",
    "سوره نساء، آیه ۷۵" to "Quran 4:75",
    "سوره مائده، آیه ۱۱۴" to "Quran 5:114",
    "سوره اعراف، آیه ۸۹" to "Quran 7:89",
    "سوره اعراف، آیه ۱۵۱" to "Quran 7:151",
    "سوره اعراف، آیه ۱۵۵" to "Quran 7:155",
    "سوره یونس، آیات ۸۵ و ۸۶" to "Quran 10:85–86",
    "سوره یوسف، آیه ۱۰۱" to "Quran 12:101",
    "سوره اسراء، آیه ۲۴" to "Quran 17:24",
    "سوره اسراء، آیه ۸۰" to "Quran 17:80",
    "سوره کهف، آیه ۱۰" to "Quran 18:10",
    "سوره انبیاء، آیه ۸۷" to "Quran 21:87",
    "سوره انبیاء، آیه ۸۹" to "Quran 21:89",
    "سوره مؤمنون، آیه ۲۹" to "Quran 23:29",
    "سوره مؤمنون، آیات ۹۷ و ۹۸" to "Quran 23:97–98",
    "سوره مؤمنون، آیه ۱۰۹" to "Quran 23:109",
    "سوره مؤمنون، آیه ۱۱۸" to "Quran 23:118",
    "سوره فرقان، آیات ۶۵ و ۶۶" to "Quran 25:65–66",
    "سوره شعراء، آیات ۸۴ و ۸۵" to "Quran 26:84–85",
    "سوره شعراء، آیات ۸۷ تا ۸۹" to "Quran 26:87–89",
    "سوره قصص، آیه ۱۶" to "Quran 28:16",
    "سوره قصص، آیه ۲۱" to "Quran 28:21",
    "سوره قصص، آیه ۲۴" to "Quran 28:24",
    "سوره عنکبوت، آیه ۳۰" to "Quran 29:30",
    "سوره صافات، آیه ۱۰۰" to "Quran 37:100",
    "سوره غافر، آیه ۷" to "Quran 40:7",
    "سوره غافر، آیات ۸ و ۹" to "Quran 40:8–9",
    "سوره احقاف، آیه ۱۵" to "Quran 46:15",
    "سوره ممتحنه، آیه ۴" to "Quran 60:4",
    "سوره ممتحنه، آیه ۵" to "Quran 60:5",
    "سوره تحریم، آیه ۸" to "Quran 66:8",
    "سوره تحریم، آیه ۱۱" to "Quran 66:11",
    "سوره نوح، آیه ۲۸" to "Quran 71:28",
    "هنگام دیدن باران؛ حصن المسلم، «الدعاء إذا نزل المطر»؛ اصل روایت: صحیح بخاری ۱۰۳۲. https://sunnah.com/bukhari:1032" to "When rain begins (Hisn al-Muslim and Sahih al-Bukhari 1032). https://sunnah.com/bukhari:1032",
    "پس از باران؛ حصن المسلم، «الذكر بعد نزول المطر»؛ صحیح بخاری ۸۴۶. https://sunnah.com/bukhari:846" to "After rainfall (Hisn al-Muslim and Sahih al-Bukhari 846). https://sunnah.com/bukhari:846",
    "هنگام وزیدن باد شدید؛ حصن المسلم، «دعاء الريح»؛ صحیح مسلم ۸۹۹b. https://sunnah.com/muslim:899b" to "In strong winds (Hisn al-Muslim and Sahih Muslim 899b). https://sunnah.com/muslim:899b",
    "عطسه‌کننده پس از عطسه می‌گوید؛ حصن المسلم، «دعاء العطاس»؛ صحیح بخاری ۶۲۲۴. https://sunnah.com/bukhari:6224" to "Said by the person who sneezes (Hisn al-Muslim and Sahih al-Bukhari 6224). https://sunnah.com/bukhari:6224",
    "شنوندهٔ مسلمان در پاسخ به عطسه‌کننده‌ای که الحمد لله گفته است می‌گوید؛ صحیح بخاری ۶۲۲۴. https://sunnah.com/bukhari:6224" to "Say this to someone who praises Allah after sneezing (Sahih al-Bukhari 6224). https://sunnah.com/bukhari:6224",
    "عطسه‌کننده در جواب «يرحمك الله» می‌گوید؛ صحیح بخاری ۶۲۲۴. https://sunnah.com/bukhari:6224" to "The person who sneezed replies with these words (Sahih al-Bukhari 6224). https://sunnah.com/bukhari:6224",
    "هنگام عیادت بیمار؛ حصن المسلم، «الدعاء للمريض في عيادته»؛ صحیح بخاری ۳۶۱۶. https://sunnah.com/bukhari:3616" to "When visiting the sick (Hisn al-Muslim and Sahih al-Bukhari 3616). https://sunnah.com/bukhari:3616",
    "دعای پیامبر برای بیمار؛ متن روایت صحیح بخاری ۵۷۴۳. https://sunnah.com/bukhari:5743" to "The Prophet’s prayer for a sick person (Sahih al-Bukhari 5743). https://sunnah.com/bukhari:5743",
)

internal val englishTasbih = mapOf(
    "سبحان الله" to EnglishDhikr("Glorifying Allah", "Glory be to Allah."),
    "الحمد لله" to EnglishDhikr("Praising Allah", "All praise belongs to Allah."),
    "لا إله إلا الله" to EnglishDhikr("Affirming Allah’s oneness", "There is no god but Allah."),
    "الله أكبر" to EnglishDhikr("Declaring Allah’s greatness", "Allah is the Greatest."),
    "أستغفر الله" to EnglishDhikr("Seeking forgiveness", "I seek Allah’s forgiveness."),
    "اللهم صل على محمد" to EnglishDhikr("Blessings upon the Prophet", "O Allah, send blessings upon Muhammad.")
)
