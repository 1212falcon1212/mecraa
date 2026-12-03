import { cleanPlaceName, placeKey } from './place.entity.js';

describe('place names', () => {
  it('trims and collapses whitespace', () => {
    expect(cleanPlaceName('  Moda   Sahil \t Parkı ')).toBe('Moda Sahil Parkı');
  });

  it('compares names with Turkish lower-casing', () => {
    expect(placeKey('IŞIK Kafe')).toBe('ışık kafe');
    expect(placeKey('İSTASYON')).toBe('istasyon');
    expect(placeKey(' Montag  Coffee ')).toBe(placeKey('montag coffee'));
  });
});
