using System.Globalization;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace GymApp.Api;

/// <summary>
/// Writes every <see cref="DateTime"/> as UTC with a trailing <c>Z</c>.
/// Timestamps read back from MySQL come out with <see cref="DateTimeKind.Unspecified"/>,
/// and without the <c>Z</c> phones read them as local time and showed them 2-3 hours early.
/// All timestamps the API stores are UTC (gym-local session times are converted
/// before they reach a DTO), so an unspecified value is UTC.
/// </summary>
public sealed class UtcDateTimeJsonConverter : JsonConverter<DateTime>
{
    public override DateTime Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
        reader.GetDateTime();

    public override void Write(Utf8JsonWriter writer, DateTime value, JsonSerializerOptions options)
    {
        var utc = value.Kind switch
        {
            DateTimeKind.Local => value.ToUniversalTime(),
            DateTimeKind.Unspecified => DateTime.SpecifyKind(value, DateTimeKind.Utc),
            _ => value,
        };
        writer.WriteStringValue(utc.ToString("yyyy-MM-dd'T'HH:mm:ss.FFFFFFF'Z'", CultureInfo.InvariantCulture));
    }
}
