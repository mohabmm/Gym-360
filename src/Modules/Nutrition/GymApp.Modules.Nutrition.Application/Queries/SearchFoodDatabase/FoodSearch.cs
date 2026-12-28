using GymApp.Common.Application.Text;
using GymApp.Modules.Nutrition.Application.DTOs;

namespace GymApp.Modules.Nutrition.Application.Queries.SearchFoodDatabase;

/// <summary>
/// What a member typed to find a food: every word must be in its Arabic or its English name, however
/// it is spelled («ارز» is «أرز»), and under either of its names in Egypt («فراخ» is «دجاج»).
/// </summary>
internal sealed class FoodSearch(string query)
{
    private static readonly string[][] SameFood =
    [
        ["فراخ", "دجاج"], ["بلح", "تمر"], ["عيش", "خبز"], ["لبن", "حليب"], ["رز", "ارز"], ["لحمه", "لحم"], ["بطاطس", "بطاطا"]
    ];

    private readonly string[][] _words = SearchText.Fold(query)
        .Split(' ', StringSplitOptions.RemoveEmptyEntries)
        .Select(NamesOf)
        .ToArray();

    // «مشوية» finds «مشوي»: the ة goes with the word beside it («فراخ مشوية», «دجاج مشوي»).
    private static string[] NamesOf(string word) =>
        SameFood.FirstOrDefault(names => names.Contains(word)) ?? [word.Length > 3 ? word.TrimEnd('ه') : word];

    public bool Finds(FoodDatabaseItemDto food)
    {
        var names = $"{SearchText.Fold(food.Name)} {SearchText.Fold(food.NameArabic)}";
        return _words.All(word => word.Any(name => names.Contains(name, StringComparison.Ordinal)));
    }
}
