using System.Security.Cryptography;
using System.Text;

namespace GymApp.Common.Domain;

/// <summary>
/// An id worked out from what a row is about, so copies of one request that arrive at the same moment
/// all ask for the same id: the database keeps the first and refuses the others.
/// </summary>
public static class StableId
{
    public static Guid From(FormattableString about) =>
        new(SHA256.HashData(Encoding.UTF8.GetBytes(FormattableString.Invariant(about))).AsSpan(0, 16));
}
