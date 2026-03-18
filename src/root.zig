//! Send values between threads using channels.

const std = @import("std");

/// Define a Channel type for sending/receiving values of T.
pub fn Channel(T: type) type {
    const unlocked: u32 = 0;

    return struct {
        next: ?T = null,
        owner: std.atomic.Value(u32) = .init(unlocked),

        /// Wait for channel to empty and write value to channel.
        pub fn send(this: *@This(), value: T) void {
            this.lock();
            defer this.unlock();

            while (this.next != null) {
                this.unlock();
                std.Thread.Futex.wait(&this.owner, unlocked);
                this.lock();
            }

            this.next = value;
        }

        /// Wait for channel to fill and read value from channel.
        pub fn receive(this: *@This()) T {
            this.lock();
            defer this.unlock();

            while (this.next == null) {
                this.unlock();
                std.Thread.Futex.wait(&this.owner, unlocked);
                this.lock();
            }

            defer this.next = null;
            return this.next.?;
        }

        fn currentId() u32 {
            return @truncate(std.Thread.getCurrentId());
        }

        fn lock(this: *@This()) void {
            const me = currentId();
            const owner = &this.owner;

            while (true) {
                if (owner.cmpxchgWeak(unlocked, me, .seq_cst, .seq_cst)) |id| {
                    std.Thread.Futex.wait(owner, id);
                } else {
                    break;
                }
            }

            std.Thread.Futex.wake(owner, 1);
        }

        fn unlock(this: *@This()) void {
            const me = currentId();
            const owner = &this.owner;

            if (owner.cmpxchgStrong(me, unlocked, .seq_cst, .seq_cst)) |_| {
                @panic("lock not acquired by current thread");
            }

            std.Thread.Futex.wake(owner, 1);
        }
    };
}

test "synchronous usage" {
    var channel: Channel(bool) = .{};

    // source
    channel.send(true);

    // sink
    const received = channel.receive();

    try std.testing.expectEqual(true, received);
}

test "asynchronous usage" {
    const local = struct {
        fn source(channel: *Channel(u8), n: u8, start: u8) void {
            for (0..n) |i| {
                const value = start + @as(u8, @intCast(i));
                channel.send(value);
            }
        }

        fn sink(channel: *Channel(u8), i: u8, results: []u8) void {
            results[i] = channel.receive();
        }
    };

    var channel: Channel(u8) = .{};
    var results: [2]u8 = undefined;

    // source
    const t1 = try std.Thread.spawn(.{}, local.source, .{ &channel, 2, 42 });

    // sinks
    const t2 = try std.Thread.spawn(.{}, local.sink, .{ &channel, 0, &results });
    const t3 = try std.Thread.spawn(.{}, local.sink, .{ &channel, 1, &results });

    t1.join();
    t2.join();
    t3.join();

    try std.testing.expectEqual(null, channel.next);
    try std.testing.expectEqual(85, results[0] + results[1]);
}
