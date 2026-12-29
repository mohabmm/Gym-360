using GymApp.Modules.Identity.Application.Common;
using StackExchange.Redis;

namespace GymApp.Modules.Identity.Infrastructure.SignInTries;

internal sealed class RedisTryStore : ITryStore
{
    private readonly IConnectionMultiplexer _redis;

    public RedisTryStore(IConnectionMultiplexer redis) => _redis = redis;

    private IDatabase Db => _redis.GetDatabase();

    private static RedisKey Tries(string account) => $"identity:wrong-passwords:{account}";
    private static RedisKey Wait(string account) => $"identity:sign-in-wait:{account}";
    private static RedisKey Turn(string account) => $"identity:sign-in-turn:{account}";

    public Task<TimeSpan?> WaitLeftAsync(string account) => Db.KeyTimeToLiveAsync(Wait(account));

    public async Task<long> CountAsync(string account) => (long)await Db.StringGetAsync(Tries(account));

    public Task<bool> TakeTurnAsync(string account) =>
        Db.StringSetAsync(Turn(account), "1", TimeSpan.FromSeconds(1), When.NotExists);

    public async Task<long> AddAsync(string account)
    {
        var count = await Db.StringIncrementAsync(Tries(account));
        await Db.KeyExpireAsync(Tries(account), SignInWait.Remembered);
        return count;
    }

    public Task WaitAsync(string account, TimeSpan duration) => 
        Db.StringSetAsync(Wait(account), "1", duration, When.NotExists);

    public Task ForgetAsync(string account) => Db.KeyDeleteAsync([Tries(account), Wait(account), Turn(account)]);
}
