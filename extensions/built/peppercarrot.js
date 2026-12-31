/// <reference path="../../hoshi.d.ts" />

// Pepper&Carrot: the smallest useful extension, for a site that publishes a
// file listing its episodes. https://www.peppercarrot.com

const files = 'https://www.peppercarrot.com/0_sources';

const comic = {
  id: 'pepper-and-carrot',
  type: 'manga',
  title: 'Pepper&Carrot',
  cover: `${files}/ep01_Potion-of-Flight/low-res/en_Pepper-and-Carrot_by-David-Revoy_E01.jpg`,
};

const episodes = async () => (await http.get(`${files}/episodes.json`)).json();

registerSource({
  async browse({ page }) {
    return { entries: page === 1 ? [comic] : [], hasNextPage: false };
  },

  async search({ query, page }) {
    const words = query.toLowerCase().match(/[a-z]+/g) || [];
    const found = page === 1 && words.length > 0 &&
      words.every((word) => 'pepper and carrot'.includes(word));
    return { entries: found ? [comic] : [], hasNextPage: false };
  },

  async details() {
    return {
      ...comic,
      description:
        'Pepper, a young witch, and her cat Carrot live in the world of Hereva, ' +
        'among potions, contests and rival schools of magic.',
      author: 'David Revoy',
      genres: ['Comedy', 'Fantasy', 'Magic'],
      status: 'ongoing',
      webUrl: 'https://www.peppercarrot.com',
      units: (await episodes()).map(({ name }) => {
        // Such as "ep01_Potion-of-Flight".
        const [, number, title] = name.match(/^ep(\d+)_(.*)$/);
        return {
          id: name,
          title: `${Number(number)}. ${title.replace(/-/g, ' ')}`,
          number: Number(number),
          webUrl: `https://www.peppercarrot.com/${settings.language || 'en'}/webcomic/${name}.html`,
        };
      }),
    };
  },

  async pages({ id }) {
    const episode = (await episodes()).find(({ name }) => name === id);
    if (!episode) throw new Error('This episode is no longer there.');
    const language = episode.translated_languages.includes(settings.language)
      ? settings.language
      : 'en';
    const number = id.slice(2, 4);
    // Page 0 is the title, and it is not counted.
    return Array.from({ length: episode.total_pages + 1 }, (_, page) => ({
      url:
        `${files}/${id}/${settings.quality || 'low-res'}/${language}_Pepper-and-Carrot_by-David-Revoy_` +
        `E${number}P${String(page).padStart(2, '0')}.jpg`,
    }));
  },
});
