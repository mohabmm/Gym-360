using GymApp.Modules.Training.Application.Exercises;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.ValueObjects;

namespace GymApp.Tests.Application.Training;

/// <summary>
/// C-8: a coach typed «بنش» and the library said it has no such exercise, because it calls it «ضغط
/// الصدر بالبار». He wrote a free one, and the client got no picture.
/// </summary>
public class ExerciseSearchTests
{
    private static readonly Exercise[] Library =
    [
        Of("Barbell Bench Press", "ضغط الصدر بالبار", MuscleGroup.Chest),
        Of("Incline Dumbbell Bench Press", "ضغط الصدر العلوي بالدمبل", MuscleGroup.Chest),
        Of("Bench Dips", "الغطس على المقعد", MuscleGroup.Triceps),
        Of("Conventional Deadlift", "الرفعة الميتة التقليدية", MuscleGroup.Back),
        Of("Close-Grip Lat Pulldown", "السحب العالي بقبضة ضيقة", MuscleGroup.Back),
        Of("Lat Pulldown", "السحب العالي", MuscleGroup.Back),
        Of("Barbell Back Squat", "سكوات خلفي بالبار", MuscleGroup.Legs),
        Of("Leg Press", "ضغط الأرجل", MuscleGroup.Legs),
        Of("Leg Extension Machine", "جهاز تمديد الأرجل", MuscleGroup.Legs),
        Of("Barbell Curl", "تبادل بالبار", MuscleGroup.Biceps),
        Of("Dumbbell Shoulder Press", "ضغط الأكتاف بالدمبل", MuscleGroup.Shoulders),
        Of("Cable Crossover", "تقاطع الكابل", MuscleGroup.Chest),
        Of("Push-Ups", "تمرين الضغط", MuscleGroup.Chest),
    ];

    private static Exercise Of(string name, string nameAr, MuscleGroup muscle) => Exercise.Create(
        new ExerciseDetails
        {
            Name = name,
            NameAr = nameAr,
            MuscleGroups = [muscle],
            Equipment = Equipment.Barbell,
            Category = ExerciseCategory.Strength,
        },
        ExerciseScope.Global);

    private static IEnumerable<string> Search(string? words) => new ExerciseSearch(words).In(Library).Select(e => e.Name);

    [Theory]
    [InlineData("بنش", "Barbell Bench Press", "Incline Dumbbell Bench Press")]
    [InlineData("بنش برس", "Barbell Bench Press", "Incline Dumbbell Bench Press")]
    [InlineData("بنش عالي", "Incline Dumbbell Bench Press")]
    [InlineData("سكوات", "Barbell Back Squat")]
    [InlineData("اسكوات", "Barbell Back Squat")]
    [InlineData("ديدليفت", "Conventional Deadlift")]
    [InlineData("ديد ليفت", "Conventional Deadlift")]
    [InlineData("لات بول", "Lat Pulldown", "Close-Grip Lat Pulldown")]
    [InlineData("سحب ضهر", "Lat Pulldown", "Close-Grip Lat Pulldown")]
    [InlineData("سحب عالى", "Lat Pulldown", "Close-Grip Lat Pulldown")]
    [InlineData("ضهر", "Conventional Deadlift", "Lat Pulldown", "Close-Grip Lat Pulldown")]
    [InlineData("ليج بريس", "Leg Press")]
    [InlineData("ليج اكستنشن", "Leg Extension Machine")]
    [InlineData("كيرل", "Barbell Curl")]
    [InlineData("شولدر", "Dumbbell Shoulder Press")]
    [InlineData("كروس", "Cable Crossover")]
    public void The_words_of_the_gym_find_the_exercise(string said, params string[] found)
    {
        Search(said).Should().Equal(found);
    }

    [Theory]
    [InlineData("bench press", "Barbell Bench Press", "Incline Dumbbell Bench Press")]
    [InlineData("PUSH-UP", "Push-Ups")]
    [InlineData("ضغط الصدر", "Barbell Bench Press", "Incline Dumbbell Bench Press", "Push-Ups")]
    [InlineData("صدر بار", "Barbell Bench Press")]
    [InlineData("ديدل", "Conventional Deadlift")]
    [InlineData("طيران")]
    public void The_names_of_the_library_still_do_in_any_order_and_half_written(string said, params string[] found)
    {
        Search(said).Should().Equal(found);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("  ")]
    [InlineData("-")]
    public void No_words_is_the_whole_library(string? said)
    {
        Search(said).Should().HaveCount(Library.Length);
    }
}
