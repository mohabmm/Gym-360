/// A money amount in Egyptian pounds (the platform's only currency). A zero-cost type, so an
/// amount cannot be mixed up with another plain `double` where money is formatted.
extension type const Egp(double amount) implements double {}
