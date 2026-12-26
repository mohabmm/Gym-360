namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>Energy and macros of <see cref="DietServing.Per"/> units of a food.</summary>
internal sealed record DietMacros(decimal Calories, decimal Protein, decimal Carbs, decimal Fat);

/// <summary>
/// How a food is measured: its <see cref="Unit"/> (g, ml or pc), the amount its macros are given
/// for, and the <see cref="Step"/> a scaled portion is rounded to (10 g, 50 ml, a whole egg, a
/// quarter loaf).
/// </summary>
internal sealed record DietServing(string Unit, decimal Per, decimal Step);

/// <summary>A food in the ready diets (values from the Egyptian food database seed where it has the food).</summary>
internal sealed record DietFood(string NameAr, string NameEn, DietServing Serving, DietMacros Macros)
{
    /// <summary>The amount a coach usually starts from, when it is not the unit's usual one.</summary>
    public decimal? Portion { get; init; }

    /// <summary>What the food is added with: one piece, a cup of a drink, or a plate's portion.</summary>
    public decimal Usual => Portion ?? Serving.Unit switch { "pc" => 1, "ml" => 250, _ => 150 };

    public DietPortion Of(decimal amount) => new(this, amount);

    /// <summary>The macros of <paramref name="amount"/> units.</summary>
    public DietMacros For(decimal amount)
    {
        var share = amount / Serving.Per;
        return new DietMacros(Macros.Calories * share, Macros.Protein * share, Macros.Carbs * share, Macros.Fat * share);
    }
}

/// <summary>An amount of a food in a meal.</summary>
internal sealed record DietPortion(DietFood Food, decimal Amount);

/// <summary>Egyptian home food the ready diets are made of.</summary>
internal static class DietFoods
{
    private const string G = "g";
    private const string Ml = "ml";
    private const string Piece = "pc";

    private static DietMacros M(decimal kcal, decimal protein, decimal carbs, decimal fat) => new(kcal, protein, carbs, fat);

    private static DietFood Grams(string ar, string en, DietMacros per100) => new(ar, en, new DietServing(G, 100, 10), per100);

    private static DietFood Pieces(string ar, string en, decimal step, DietMacros each) => new(ar, en, new DietServing(Piece, 1, step), each);

    private static DietFood Millilitres(string ar, string en, DietMacros per100) => new(ar, en, new DietServing(Ml, 100, 50), per100);

    public static readonly DietFood Ful = Grams("فول مدمس", "Ful medames", M(94, 6.5m, 15, 0.5m)) with { Portion = 200 };
    public static readonly DietFood Egg = Pieces("بيض مسلوق", "Boiled egg", 1, M(78, 6, 0.5m, 5)) with { Portion = 2 };
    public static readonly DietFood Bread = Pieces("عيش بلدي", "Baladi bread (loaf)", 0.25m, M(210, 7, 42, 1));
    public static readonly DietFood Chicken = Grams("فراخ مشوية", "Grilled chicken", M(154, 23.3m, 0, 6.7m));
    public static readonly DietFood Rice = Grams("رز مطبوخ", "Cooked rice", M(130, 2.7m, 28.7m, 0.3m));
    public static readonly DietFood Pasta = Grams("مكرونة مسلوقة", "Boiled pasta", M(131, 4.5m, 25, 1));
    public static readonly DietFood Potato = Grams("بطاطس مسلوقة", "Boiled potato", M(77, 2, 18, 0.1m));
    public static readonly DietFood SweetPotato = Grams("بطاطا مشوية", "Baked sweet potato", M(90, 1.3m, 20.7m, 0.1m));
    public static readonly DietFood Salad = Grams("سلطة خضرا", "Green salad", M(20, 1.3m, 3.3m, 0.2m)) with { Portion = 200 };
    public static readonly DietFood Cucumber = Grams("خيار", "Cucumber", M(15, 1, 3, 0.1m)) with { Portion = 100 };
    public static readonly DietFood Yogurt = Grams("زبادي يوناني", "Greek yogurt", M(97, 13.3m, 4, 2.7m)) with { Portion = 170 };
    public static readonly DietFood Cottage = Grams("جبنة قريش", "Cottage cheese", M(98, 11, 3.4m, 4.3m));
    public static readonly DietFood WhiteCheese = Grams("جبنة بيضا", "White cheese", M(250, 13.3m, 3.3m, 20)) with { Portion = 50 };
    public static readonly DietFood Tuna = Grams("تونة مصفّاة", "Tuna in water", M(116, 26, 0, 1)) with { Portion = 120 };
    public static readonly DietFood Fish = Grams("سمك بلطي مشوي", "Grilled tilapia", M(108, 22.7m, 0, 2)) with { Portion = 200 };
    public static readonly DietFood Kofta = Grams("كفتة مشوية", "Grilled kofta", M(193, 16.7m, 2, 13.3m));
    public static readonly DietFood Liver = Grams("كبدة", "Liver (kebda)", M(149, 20, 3.3m, 6));
    public static readonly DietFood Molokhia = Grams("ملوخية", "Molokhia", M(34, 2, 4, 1.2m)) with { Portion = 250 };
    public static readonly DietFood Lentils = Millilitres("شوربة عدس", "Lentil soup", M(60, 4, 10, 0.3m));
    public static readonly DietFood Milk = Millilitres("لبن", "Milk", M(60, 3.2m, 4.8m, 3.2m));
    public static readonly DietFood Oats = Grams("شوفان", "Oats", M(380, 12.5m, 67.5m, 7.5m)) with { Portion = 50 };
    public static readonly DietFood Hummus = Grams("حمص بالطحينة", "Hummus", M(166, 8, 14, 10)) with { Portion = 60 };
    public static readonly DietFood Koshari = Grams("كشري", "Koshari", M(117, 4, 21.7m, 1.7m)) with { Portion = 350 };
    public static readonly DietFood Taameya = Grams("طعمية", "Ta'ameya", M(333, 13, 31, 18)) with { Portion = 75 };
    public static readonly DietFood Banana = Pieces("موز", "Banana", 1, M(107, 1, 27, 0.4m));
    public static readonly DietFood Orange = Pieces("برتقال", "Orange", 1, M(70, 1, 18, 0.2m));
    public static readonly DietFood Dates = Pieces("بلح", "Date", 1, M(22, 0.2m, 6, 0)) with { Portion = 3 };
    public static readonly DietFood PeanutButter = Grams("زبدة فول سوداني", "Peanut butter", M(594, 22, 22, 50)) with { Portion = 15 };
    public static readonly DietFood Almonds = Grams("لوز", "Almonds", M(577, 20, 20, 50)) with { Portion = 20 };
    public static readonly DietFood Honey = Grams("عسل نحل", "Honey", M(304, 0.3m, 81, 0)) with { Portion = 10 };

    // ---- Not in the ready diets: what coaches also write in a plan ----
    private static readonly DietFood[] More =
    {
        Pieces("بيض أومليت", "Omelette egg", 1, M(100, 6.5m, 0.6m, 7.8m)) with { Portion = 2 },
        Pieces("بياض بيض", "Egg white", 1, M(17, 3.6m, 0.2m, 0.1m)) with { Portion = 3 },
        Pieces("توست أسمر", "Brown toast (slice)", 1, M(75, 3.5m, 13, 1)) with { Portion = 2 },
        Grams("صدور فراخ مشوية", "Grilled chicken breast", M(165, 31, 0, 3.6m)),
        Grams("لحمة حمرا مشوية", "Grilled beef", M(217, 26, 0, 12)),
        Grams("ديك رومي مدخن", "Smoked turkey", M(104, 17, 4, 2)) with { Portion = 60 },
        Grams("جمبري مشوي", "Grilled shrimp", M(99, 21, 0, 1)),
        Grams("سلمون مشوي", "Grilled salmon", M(206, 22, 0, 12)),
        Grams("شاورما فراخ", "Chicken shawarma", M(210, 14, 15, 11)),
        Grams("رز بني مطبوخ", "Cooked brown rice", M(123, 2.7m, 25.6m, 1)),
        Grams("برغل مطبوخ", "Cooked bulgur", M(83, 3.1m, 18.6m, 0.2m)),
        Grams("خضار سوتيه", "Sauteed vegetables", M(65, 2.5m, 8, 2.5m)),
        Grams("بامية", "Okra stew", M(60, 2, 7.5m, 2.5m)) with { Portion = 250 },
        Grams("فاصوليا بيضا", "White bean stew", M(110, 6.5m, 17, 2)) with { Portion = 200 },
        Grams("طماطم", "Tomato", M(18, 0.9m, 3.9m, 0.2m)) with { Portion = 100 },
        Grams("زبادي عادي", "Plain yogurt", M(61, 3.5m, 4.7m, 3.3m)) with { Portion = 170 },
        Millilitres("لبن خالي الدسم", "Skimmed milk", M(35, 3.4m, 5, 0.1m)),
        Pieces("تفاح", "Apple", 1, M(95, 0.5m, 25, 0.3m)),
        Pieces("جوافة", "Guava", 1, M(68, 2.6m, 14, 1)),
        Grams("بطيخ", "Watermelon", M(30, 0.6m, 7.5m, 0.2m)) with { Portion = 250 },
        Grams("مانجو", "Mango", M(60, 0.8m, 15, 0.4m)),
        Grams("فراولة", "Strawberries", M(32, 0.7m, 7.7m, 0.3m)),
        Grams("عين جمل", "Walnuts", M(654, 15, 14, 65)) with { Portion = 20 },
        Pieces("معلقة زيت زيتون", "Olive oil (tablespoon)", 0.5m, M(119, 0, 0, 13.5m)),
        Pieces("معلقة طحينة", "Tahini (tablespoon)", 0.5m, M(89, 2.6m, 3.2m, 8)),
        Pieces("سكوب واي بروتين", "Whey protein (scoop)", 0.5m, M(120, 24, 3, 1.5m)),
    };

    /// <summary>Every food a coach can pick from while writing a plan, by Arabic name.</summary>
    public static readonly IReadOnlyList<DietFood> All = new[]
        {
            Ful, Egg, Bread, Chicken, Rice, Pasta, Potato, SweetPotato, Salad, Cucumber, Yogurt, Cottage, WhiteCheese, Tuna, Fish,
            Kofta, Liver, Molokhia, Lentils, Milk, Oats, Hummus, Koshari, Taameya, Banana, Orange, Dates, PeanutButter, Almonds, Honey,
        }
        .Concat(More)
        .OrderBy(f => f.NameAr, StringComparer.Ordinal)
        .ToList();
}
