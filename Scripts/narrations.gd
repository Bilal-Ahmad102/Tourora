## Audio guide content for each point of interest (Module 13), keyed by POI id.
## audio: the voice-over. prompt: shown while standing in the area.
## lines: [start second, text] subtitles. Times are where the pauses between sentences end in
## the audio (ffmpeg silencedetect). Text is translated through Assets/Localization/translations.csv.
## Voice-overs: lighthouse from Edge TTS; the others from luvvoice.com, voice Jenny (en-US).

const DATA = {
	"lighthouse": {
		"audio": "res://Assets/Audio/narration/lighthouse.mp3",
		"prompt": "E   Hear about the lighthouse",
		"lines": [
			[0.05, "Welcome to Lighthouse Point in Santa Cruz, California."],
			[3.64, "The first lighthouse here was a wooden keeper's house with a tower on its roof, first lit in 1870."],
			[10.33, "Laura Hecox took over from her father in 1883 and kept the light for thirty-three years."],
			[16.16, "That old lighthouse was torn down in 1948."],
			[19.56, "In 1965, an eighteen-year-old named Mark Abbott drowned while bodysurfing a few miles from here, and his parents built this red brick lighthouse in his memory."],
			[29.41, "It was finished in 1967."],
			[31.76, "Since 1986 it has housed the Santa Cruz Surfing Museum, the first surfing museum in the world."],
			[38.23, "Just offshore is Steamer Lane, one of the best-known surf breaks in California."],
		],
	},
	"bistro": {
		"audio": "res://Assets/Audio/narration/bistro.mp3",
		"prompt": "E   Hear about the bistro",
		"lines": [
			[0.28, "Welcome to a Paris street, lined with cafés, shops and apartment buildings."],
			[5.59, "Small restaurants like the one beside you are called bistros. They serve simple food and wine at modest prices."],
			[13.16, "A popular story says the name comes from Russian soldiers in Paris in 1814, who shouted \"bystro\", meaning quickly, to hurry their waiters."],
			[22.60, "Historians doubt it, because the word only appears in French decades later."],
			[27.42, "Many buildings here follow the style of Baron Haussmann's rebuilding of Paris, begun in 1853: stone fronts, iron balconies and slate roofs."],
			[38.25, "Taking a terrace table and watching the street go by is a favourite Paris pastime."],
		],
	},
	"babusar_top": {
		"audio": "res://Assets/Audio/narration/babusar_top.mp3",
		"prompt": "E   Hear about Babusar Top",
		"lines": [
			[0.28, "Welcome to Babusar Top, a mountain pass in northern Pakistan."],
			[4.65, "At 4,173 metres, or 13,691 feet, it is one of the highest road crossings in the country."],
			[13.99, "It sits at the northern end of the Kaghan Valley and links Khyber Pakhtunkhwa with Gilgit-Baltistan."],
			[19.74, "The road over the pass runs down to Chilas, on the Karakoram Highway."],
			[24.40, "Heavy snow closes it in winter, so it is usually open only from May to September."],
			[29.75, "In summer, visitors drive up from the valley to see the snow and the view from the top."],
			[35.52, "The road is steep, so drivers go down in low gear to save their brakes."],
		],
	},
	"deosai": {
		"audio": "res://Assets/Audio/narration/deosai.mp3",
		"prompt": "E   Hear about the Deosai Plains",
		"lines": [
			[0.28, "Welcome to the Deosai Plains in Gilgit-Baltistan, Pakistan."],
			[4.64, "At an average height of 4,114 metres, they are among the highest plateaus in the world."],
			[11.42, "In the Shina language, Deosai means shadow of a giant."],
			[15.43, "The national park was created in 1993 to protect the Himalayan brown bear."],
			[21.08, "Their numbers have grown from 19 bears that year to 78 in 2022."],
			[26.52, "Snow covers the plains for much of the year, but in summer they fill with wildflowers."],
		],
	},
}
