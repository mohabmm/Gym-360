using FluentAssertions;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Gyms;

/// <summary>Places in a group class: never more than the room holds, then a waiting list if the gym wants one.</summary>
public sealed class GymClassBookingTests
{
    private static GymClass ClassFor(int people, bool waitlist = false) =>
        GymClass.Create(Guid.NewGuid(), Guid.NewGuid(), new GymClassDetails
        {
            Name = "Zumba",
            Schedule = new ClassSchedule(DayOfWeek.Sunday, new TimeOnly(19, 0), 60, IsRecurring: true),
            Capacity = people,
            WaitlistEnabled = waitlist,
        });

    [Fact]
    public void The_last_place_is_confirmed_and_the_next_person_is_told_it_is_full()
    {
        var zumba = ClassFor(people: 2);

        zumba.Book(Guid.NewGuid()).Value.Status.Should().Be(BookingStatus.Confirmed);
        zumba.Book(Guid.NewGuid()).Value.Status.Should().Be(BookingStatus.Confirmed);

        zumba.Book(Guid.NewGuid()).Error.Code.Should().Be("Gyms.ClassFull");
        zumba.Bookings.Should().HaveCount(2);
    }

    [Fact]
    public void With_a_waiting_list_the_next_person_waits_instead()
    {
        var zumba = ClassFor(people: 1, waitlist: true);
        zumba.Book(Guid.NewGuid());

        zumba.Book(Guid.NewGuid()).Value.Status.Should().Be(BookingStatus.Waitlisted);
    }

    [Fact]
    public void A_member_books_once_and_may_book_again_after_cancelling()
    {
        var zumba = ClassFor(people: 5);
        var member = Guid.NewGuid();
        var booking = zumba.Book(member).Value;

        zumba.Book(member).Error.Code.Should().Be("Gyms.ClassAlreadyBooked");
        booking.Cancel().IsSuccess.Should().BeTrue();
        booking.Cancel().IsFailure.Should().BeTrue("it is already cancelled");

        zumba.Book(member).IsSuccess.Should().BeTrue();
    }

    [Fact]
    public void A_cancelled_place_can_be_taken_by_someone_else()
    {
        var zumba = ClassFor(people: 1);
        zumba.Book(Guid.NewGuid()).Value.Cancel();

        zumba.Book(Guid.NewGuid()).Value.Status.Should().Be(BookingStatus.Confirmed);
    }

    [Fact]
    public void A_cancelled_class_takes_no_bookings()
    {
        var zumba = ClassFor(people: 5);
        zumba.Cancel().IsSuccess.Should().BeTrue();

        zumba.Book(Guid.NewGuid()).IsFailure.Should().BeTrue();
        zumba.Cancel().IsFailure.Should().BeTrue();
    }
}
